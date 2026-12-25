import subprocess
import argparse
import time
import math


def time_to_string(t: int):
    # return f"{t}ns | {t // 10**3}us | {t //10**6}ms"
    return f"{t //10**6}ms"


parser = argparse.ArgumentParser(prog="benchmark")
parser.add_argument("--programs", required=True)
parser.add_argument("--needs_zig_compile", action="store_true")
parser.add_argument("--input", required=True)
parser.add_argument("--output", required=True)
parser.add_argument("--iterations", default=10)

args = parser.parse_args()
programs = args.programs.split(',')
needs_zig_compile = args.needs_zig_compile
iterations = int(args.iterations)
input_path = args.input
output_path = args.output


for program in programs:
    if needs_zig_compile:
        print("Compiling", program)
        subprocess.run(f"zig build-exe -O fast {program}.zig".split())

    print("Benchmarking", program)
    times = []
    for _ in range(iterations):
        in_file = open(input_path, "r")
        out_file = open(output_path, "w")

        start = time.perf_counter_ns()
        subprocess.run([f"./{program}"], stdin=in_file, stdout=out_file)
        elapsed = time.perf_counter_ns() - start
        times.append(elapsed)

        in_file.close()
        out_file.close()
    times.sort()
    average = sum(times) // len(times)
    median = times[math.floor(len(times) / 2)]
    if ~len(times) & 1:
        median = (median + times[math.ceil(len(times) / 2)]) // 2
    print("\taverage:", time_to_string(average))
    print("\tmedian:", time_to_string(median))
    p = (len(times) - 1) * 0.9
    i = math.ceil(p)
    print(f"\t90pp ({p}):", time_to_string(times[i]))
    p = (len(times) - 1) * 0.95
    i = math.ceil(p)
    print(f"\t95pp ({p}):", time_to_string(times[i]))
