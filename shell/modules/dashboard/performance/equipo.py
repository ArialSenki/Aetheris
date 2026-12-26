"""One bounded sample for the expanded dashboard. No daemon or privileged I/O."""
import json
import os
import subprocess
import sys


def read(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as stream:
            return stream.read(1024 * 1024).strip()
    except OSError:
        return ""


def present_ids(value):
    numbers = []
    for span in value.split(","):
        left, _, right = span.partition("-")
        if left.isdecimal() and (not right or right.isdecimal()):
            numbers.extend(range(int(left), min(8192, int(right or left) + 1)))
    return sorted(set(numbers))


def cpu():
    # Keep the real IDs, including offline siblings omitted from /proc/stat.
    counters = {}
    for line in read("/proc/stat").splitlines():
        fields = line.split()
        if len(fields) < 6 or not fields[0].startswith("cpu") or not fields[0][3:].isdecimal():
            continue
        try:
            ticks = list(map(int, fields[1:9]))  # guest times are already in user/nice
        except ValueError:
            continue
        counters[int(fields[0][3:])] = (sum(ticks), ticks[3] + ticks[4])
    path = "/sys/devices/system/cpu/"
    ids = present_ids(read(path + "present")) or sorted(counters)
    clocks = []
    threads = []
    for index in ids[:64]:
        pair = counters.get(index)
        freq = read(f"{path}cpu{index}/cpufreq/scaling_cur_freq") if pair else ""
        khz = int(freq) if freq.isdecimal() else None
        if khz:
            clocks.append(khz)
        threads.append({"id": index, "ticks": pair, "khz": khz})
    return {"online": len(counters), "present": len(ids), "threads": threads,
            "khz": int(sum(clocks) / len(clocks)) if clocks else None}


def memory():
    fields = {}
    for line in read("/proc/meminfo").splitlines():
        words = line.split()
        if len(words) > 1 and words[1].isdecimal():
            fields[words[0].rstrip(":")] = int(words[1])
    usage = {"available": fields.get("MemAvailable"), "swap": fields.get("SwapTotal")}
    if "SwapTotal" in fields and "SwapFree" in fields:
        usage["swapUsed"] = max(0, fields["SwapTotal"] - fields["SwapFree"])
    return usage


def nvidia():
    driver = read("/sys/module/nvidia/version")
    if not driver:
        return {}
    fields = ("utilization.gpu", "temperature.gpu", "memory.used", "memory.total",
              "power.draw", "clocks.current.graphics")
    values = {"driver": driver}
    # The compact GPU service also uses the first NVIDIA card. Subscribe to
    # either its query or this richer one, never run two recurring probes.
    try:
        raw = subprocess.check_output(
            ["/usr/bin/nvidia-smi", "--id=0", "--query-gpu=" + ",".join(fields),
             "--format=csv,noheader,nounits"],
            timeout=1.0, text=True, stderr=subprocess.DEVNULL,
            env={**os.environ, "LC_ALL": "C"})
        for key, token in zip(fields, raw.splitlines()[0].split(",")):
            token = token.strip()
            if token.replace(".", "", 1).isdecimal():
                values[key] = float(token)
    except (OSError, subprocess.SubprocessError, IndexError, UnicodeError):
        pass
    return values


def snapshot(flags):
    return {name: getter() for name, getter in (("cpu", cpu), ("memory", memory), ("nvidia", nvidia))
            if name in flags}


if __name__ == "__main__":
    print(json.dumps(snapshot(sys.argv[1:]), separators=(",", ":"), allow_nan=False))
