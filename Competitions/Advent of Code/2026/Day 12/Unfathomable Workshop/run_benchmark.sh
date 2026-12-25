#!/bin/bash
pypy3 benchmark.py \
  --program="code,code1_original,code2_with_enums,code3_maps_simple_locality,code4_matrix_lib,code5_no_arraylist_on_graph" \
  --input=in.txt \
  --output=out.txt \
  --iterations=20 \
  --needs_zig_compile

# pypy3 benchmark.py \
#   --program="code" \
#   --input=in.txt \
#   --output=out.txt \
#   --iterations=20 \
  # --needs_zig_compile