#include "ggml-backend.h"
#include "parakeet.h"
#include "whisper.h"

#include <atomic>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <cstdio>
#include <cstring>
#include <deque>
#include <mutex>
#include <string>
#include <thread>
#include <unistd.h>
#include <vector>

static const int SR = 16000;
static const int WIN = 512;

static void quiet(enum ggml_log_level, const char *, void *) {}

static double now() {
    using namespace std::chrono;
    return duration<double>(steady_clock::now().time_since_epoch()).count();
}

static std::string esc(const std::string & s) {
    std::string o;
    for (unsigned char c : s) {
        if (c == '"' || c == '\\') { o += '\\'; o += (char) c; }
        else if (c < 0x20) o += ' ';
        else o += (char) c;
    }
    return o;
}

static std::mutex outm;
static void say(const std::string & line) {
    std::lock_guard<std::mutex> g(outm);
    fputs(line.c_str(), stdout);
    fputc('\n', stdout);
    fflush(stdout);
}

static std::vector<std::string> words(const std::string & s) {
    std::vector<std::string> w;
    std::string c;
    for (char ch : s) {
        if (ch == ' ') { if (!c.empty()) w.push_back(c); c.clear(); }
        else c += ch;
    }
    if (!c.empty()) w.push_back(c);
    return w;
}

static std::string join(const std::vector<std::string> & w, size_t a, size_t b) {
    std::string s;
    for (size_t i = a; i < b && i < w.size(); i++) { if (!s.empty()) s += ' '; s += w[i]; }
    return s;
}

static std::string bare(const std::string & w) {
    std::string o;
    for (size_t i = 0; i < w.size(); i++) {
        unsigned char c = w[i], d = i + 1 < w.size() ? w[i + 1] : 0;
        if (c < 0x80) { if (isalnum(c)) o += (char) tolower(c); continue; }
        if (c == 0xD0 && d >= 0x90 && d <= 0x9F) { o += (char) 0xD0; o += (char) (d + 0x20); i++; continue; }
        if (c == 0xD0 && d >= 0xA0 && d <= 0xAF) { o += (char) 0xD1; o += (char) (d - 0x20); i++; continue; }
        if (c == 0xD0 && d >= 0x80 && d <= 0x8F) { o += (char) 0xD1; o += (char) (d + 0x10); i++; continue; }
        o += (char) c;
    }
    return o;
}

struct Engine {
    parakeet_context * pk = nullptr;
    whisper_context * wh = nullptr;
    std::string lang = "auto";

    bool open(const std::string & path, bool gpu) {
        if (path.find("parakeet") != std::string::npos) {
            auto p = parakeet_context_default_params();
            p.use_gpu = gpu;
            pk = parakeet_init_from_file_with_params(path.c_str(), p);
            return pk != nullptr;
        }
        auto p = whisper_context_default_params();
        p.use_gpu = gpu;
        p.flash_attn = true;
        wh = whisper_init_from_file_with_params(path.c_str(), p);
        return wh != nullptr;
    }

    std::string run(const std::vector<float> & pcm) {
        std::vector<float> a = pcm;
        const size_t least = SR * 11 / 10;
        if (a.size() < least) a.resize(least, 0.0f);
        std::string s;
        if (pk) {
            auto p = parakeet_full_default_params(PARAKEET_SAMPLING_GREEDY);
            p.n_threads = 4;
            p.no_context = true;
            if (parakeet_full(pk, p, a.data(), (int) a.size()) != 0) return "";
            for (int i = 0; i < parakeet_full_n_segments(pk); i++) {
                if (!s.empty()) s += ' ';
                s += parakeet_full_get_segment_text(pk, i);
            }
        } else {
            auto p = whisper_full_default_params(WHISPER_SAMPLING_GREEDY);
            p.n_threads = 4;
            p.language = lang.c_str();
            p.no_context = true;
            p.no_timestamps = true;
            p.suppress_nst = true;
            p.print_progress = false;
            p.print_realtime = false;
            p.print_timestamps = false;
            if (whisper_full(wh, p, a.data(), (int) a.size()) != 0) return "";
            for (int i = 0; i < whisper_full_n_segments(wh); i++) s += whisper_full_get_segment_text(wh, i);
        }
        return join(words(s), 0, 100000);
    }

    void close() {
        if (pk) parakeet_free(pk);
        if (wh) whisper_free(wh);
    }
};

int main(int argc, char ** argv) {
    if (argc > 1 && !strcmp(argv[1], "--version")) { puts("2"); return 0; }
    std::string model, vadp, lang = "auto";
    bool gpu = true, hold = false, levels = false;
    double every = 0.45, hush = 0.55, longest = 11.0;
    for (int i = 1; i < argc; i++) {
        std::string a = argv[i];
        auto next = [&]() { return i + 1 < argc ? std::string(argv[++i]) : std::string(); };
        if (a == "--model") model = next();
        else if (a == "--vad") vadp = next();
        else if (a == "--lang") lang = next();
        else if (a == "--cpu") gpu = false;
        else if (a == "--hold") hold = true;
        else if (a == "--levels") levels = true;
        else if (a == "--every") every = atof(next().c_str());
    }
    parakeet_log_set(quiet, nullptr);
    whisper_log_set(quiet, nullptr);
    ggml_backend_load_all();

    Engine en;
    en.lang = lang;
    if (!en.open(model, gpu)) { say("{\"t\":\"error\",\"what\":\"model\"}"); return 2; }
    whisper_vad_context * vad = nullptr;
    if (!hold || !vadp.empty()) {
        auto vp = whisper_vad_default_context_params();
        vp.n_threads = 1;
        vp.use_gpu = false;
        vad = whisper_vad_init_from_file_with_params(vadp.c_str(), vp);
        if (!vad) { say("{\"t\":\"error\",\"what\":\"vad\"}"); return 2; }
    }
    en.run(std::vector<float>(SR, 0.0f));
    say("{\"t\":\"ready\"}");

    std::mutex m;
    std::condition_variable cv;
    std::deque<float> q;
    bool eof = false;
    std::thread reader([&]() {
        std::vector<int16_t> b(800);
        size_t have = 0;
        while (true) {
            ssize_t n = read(0, (char *) b.data() + have, b.size() * 2 - have);
            if (n <= 0) break;
            have += n;
            if (have < b.size() * 2) continue;
            have = 0;
            double e = 0;
            {
                std::lock_guard<std::mutex> g(m);
                for (int16_t v : b) { float f = v / 32768.0f; q.push_back(f); e += f * f; }
            }
            cv.notify_one();
            if (levels) {
                double db = 10 * std::log10(e / b.size() + 1e-9);
                double v = std::min(1.0, std::max(0.0, (db + 55) / 43));
                char s[64];
                snprintf(s, sizeof s, "{\"t\":\"lvl\",\"v\":%.3f}", v);
                say(s);
            }
        }
        {
            std::lock_guard<std::mutex> g(m);
            size_t k = have / 2;
            for (size_t i = 0; i < k; i++) q.push_back(b[i] / 32768.0f);
            eof = true;
        }
        cv.notify_one();
    });

    std::vector<float> utt, pre, frame;
    std::vector<std::string> last;
    size_t fixed = 0, seen = 0, heard = 0;
    int voiced = 0;
    bool speech = false;
    double silent = 0;
    int id = 0, run = 0;
    size_t quietAt = 0;
    float quietP = 2;

    auto part = [&]() {
        double t0 = now();
        auto w = words(en.run(utt));
        double ms = (now() - t0) * 1000;
        size_t k = 0;
        if (!w.empty() && w.back().size() > 1 && w.back().back() == '.') w.back().pop_back();
        while (k < w.size() && k < last.size() && bare(w[k]) == bare(last[k])) k++;
        fixed = std::max(k, std::min(fixed, w.size() > 3 ? w.size() - 3 : 0));
        last = w;
        char s[96];
        snprintf(s, sizeof s, "{\"t\":\"part\",\"id\":%d,\"ms\":%.0f,\"len\":%.1f,", id, ms, utt.size() / (double) SR);
        if (!w.empty())
            say(std::string(s) + "\"sure\":\"" + esc(join(w, 0, fixed)) + "\",\"tail\":\"" + esc(join(w, fixed, w.size())) + "\"}");
        seen = utt.size();
    };
    auto finish = [&](const std::vector<float> & a) {
        double t0 = now();
        std::string s = en.run(a);
        char h[96];
        snprintf(h, sizeof h, "{\"t\":\"final\",\"id\":%d,\"ms\":%.0f,\"len\":%.1f,", id, (now() - t0) * 1000, a.size() / (double) SR);
        if (s.empty() && last.empty()) return;
        say(std::string(h) + "\"text\":\"" + esc(s) + "\"}");
        id++;
        last.clear();
        fixed = 0;
        seen = 0;
        quietP = 2;
        quietAt = 0;
    };

    while (true) {
        std::vector<float> in;
        bool done;
        {
            std::unique_lock<std::mutex> g(m);
            cv.wait(g, [&]() { return q.size() >= (size_t) WIN || eof; });
            in.assign(q.begin(), q.end());
            q.clear();
            done = eof;
        }
        if (hold) {
            utt.insert(utt.end(), in.begin(), in.end());
            for (; vad && heard + WIN <= utt.size(); heard += WIN) {
                whisper_vad_detect_speech_no_reset(vad, utt.data() + heard, WIN);
                if (whisper_vad_n_probs(vad) > 0 && whisper_vad_probs(vad)[0] > 0.5f) voiced++;
            }
            const bool talk = !vad || voiced >= 4;
            if (done) { if (talk && utt.size() > (size_t) SR / 4) finish(utt); break; }
            if (voiced >= 14 - (vad ? 0 : 14) && utt.size() - seen > every * SR && utt.size() > (size_t) SR * 6 / 10) part();
            continue;
        }
        frame.insert(frame.end(), in.begin(), in.end());
        size_t at = 0;
        for (; at + WIN <= frame.size(); at += WIN) {
            const float * f = frame.data() + at;
            whisper_vad_detect_speech_no_reset(vad, f, WIN);
            float p = whisper_vad_n_probs(vad) > 0 ? whisper_vad_probs(vad)[0] : 0;
            if (!speech) {
                pre.insert(pre.end(), f, f + WIN);
                if (pre.size() > (size_t) SR / 2) pre.erase(pre.begin(), pre.end() - SR / 2);
                run = p > 0.55f ? run + 1 : 0;
                if (run >= 3) { speech = true; silent = 0; run = 0; utt = pre; pre.clear(); }
                continue;
            }
            utt.insert(utt.end(), f, f + WIN);
            silent = p < 0.35f ? silent + WIN / (double) SR : 0;
            if (utt.size() > longest * 0.6 * SR && p <= quietP) { quietP = p; quietAt = utt.size(); }
            if (silent >= hush) {
                finish(utt);
                utt.clear();
                speech = false;
                whisper_vad_reset_state(vad);
            } else if (utt.size() > longest * SR) {
                size_t cut = quietAt ? quietAt : utt.size();
                std::vector<float> a(utt.begin(), utt.begin() + cut), b(utt.begin() + cut, utt.end());
                finish(a);
                utt = b;
            }
        }
        frame.erase(frame.begin(), frame.begin() + at);
        if (done) { if (speech && !utt.empty()) finish(utt); break; }
        if (speech && utt.size() - seen > every * SR && utt.size() > (size_t) SR * 7 / 10) part();
    }
    reader.join();
    say("{\"t\":\"end\"}");
    if (vad) whisper_vad_free(vad);
    en.close();
    return 0;
}
