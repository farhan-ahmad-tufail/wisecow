#!/usr/bin/env python3
"""Summarise an Apache/Nginx access log (common or combined format)."""
import argparse
import gzip
import re
import sys
from collections import Counter

LINE = re.compile(
    r'^(?P<ip>\S+) \S+ \S+ \[[^\]]+\] '
    r'"(?P<request>(?:[^"\\]|\\.)*)" (?P<status>\d{3}) (?P<size>\d+|-)'
)


def analyse(lines):
    ips, pages, statuses, not_found = Counter(), Counter(), Counter(), Counter()
    total = skipped = sent = 0
    for line in lines:
        match = LINE.match(line)
        if not match:
            skipped += 1
            continue
        total += 1
        parts = match["request"].split()
        path = parts[1].split("?")[0] if len(parts) >= 2 else "<malformed>"
        ips[match["ip"]] += 1
        pages[path] += 1
        statuses[match["status"]] += 1
        sent += 0 if match["size"] == "-" else int(match["size"])
        if match["status"] == "404":
            not_found[path] += 1
    return total, skipped, sent, ips, pages, statuses, not_found


def section(title, counter, top):
    rows = [f"  {count:>7}  {key}" for key, count in counter.most_common(top)]
    return "\n".join(["", title, *(rows or ["  (none)"])])


def report(data, top):
    total, skipped, sent, ips, pages, statuses, not_found = data
    errors = sum(n for code, n in statuses.items() if code[0] in "45")
    rate = errors / total * 100 if total else 0
    return "\n".join([
        "=== Access Log Summary ===",
        f"Requests parsed : {total}",
        f"Lines skipped   : {skipped}",
        f"Unique IPs      : {len(ips)}",
        f"404 errors      : {statuses['404']}",
        f"4xx/5xx rate    : {rate:.1f}%",
        f"Bytes sent      : {sent}",
        section("Status codes", statuses, None),
        section(f"Top {top} pages", pages, top),
        section(f"Top {top} IP addresses", ips, top),
        section(f"Top {top} missing pages (404)", not_found, top),
    ])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("logfile", help="access log, plain or .gz")
    parser.add_argument("-n", "--top", type=int, default=5)
    parser.add_argument("-o", "--output", help="also write the report to a file")
    args = parser.parse_args()

    opener = gzip.open if args.logfile.endswith(".gz") else open
    try:
        with opener(args.logfile, "rt", errors="replace") as handle:
            text = report(analyse(handle), args.top)
        print(text)
        if args.output:
            with open(args.output, "w") as out:
                out.write(text + "\n")
    except OSError as exc:
        sys.exit(f"error: {exc}")


if __name__ == "__main__":
    main()
