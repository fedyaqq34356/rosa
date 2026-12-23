#!/bin/bash
W=${W:-$HOME/.cache/rosa-speech/whisper.cpp}
O=${1:-$HOME/.cache/rosa-speech/rosa-hear}
g++ -O2 -std=c++17 -Wall "$(dirname "$0")/rosa-hear.cpp" -I$W/include -I$W/ggml/include -L$W/build/bin -lwhisper -lparakeet -lggml -lggml-base -Wl,-rpath,$W/build/bin -o "$O"
