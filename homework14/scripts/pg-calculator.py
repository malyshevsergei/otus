#!/usr/bin/env python3
"""
Ceph PG count calculator.
Implements the formula recommended by the Ceph documentation:
    Total_PGs = (Total_OSDs × PGs_per_OSD) / replica_size
    → floor to nearest power of 2 (conservative start — PGs can only increase)

Usage:
    python3 scripts/pg-calculator.py --osds 9 --replica 3 --pools rbd-pool:60 cephfs-data:30 cephfs-meta:10
"""

import argparse
import math


def floor_power_of_2(n: int) -> int:
    """Return the largest power of 2 that is <= n."""
    if n < 1:
        return 1
    return 1 << (n.bit_length() - 1)


def calculate(total_osds: int, replica_size: int, target_per_osd: int = 100) -> int:
    raw = (total_osds * target_per_osd) / replica_size
    return floor_power_of_2(int(raw))


def main():
    parser = argparse.ArgumentParser(description="Ceph PG calculator")
    parser.add_argument("--osds",     type=int,   required=True, help="Total number of OSDs")
    parser.add_argument("--replica",  type=int,   default=3,     help="Replication factor (default: 3)")
    parser.add_argument("--per-osd",  type=int,   default=100,   help="Target PGs per OSD (default: 100)")
    parser.add_argument("--pools",    nargs="+",  default=[],
                        help="Pool allocations as name:pct pairs, e.g. rbd:60 cephfs-data:30 cephfs-meta:10")
    args = parser.parse_args()

    total_pg_budget = calculate(args.osds, args.replica, args.per_osd)
    raw_pg = (args.osds * args.per_osd) / args.replica

    print(f"\n{'='*55}")
    print(f"  Ceph PG Calculator")
    print(f"{'='*55}")
    print(f"  Total OSDs     : {args.osds}")
    print(f"  Replica size   : {args.replica}")
    print(f"  Target PG/OSD  : {args.per_osd}")
    print(f"  Raw PG budget  : {raw_pg:.1f}")
    print(f"  Rounded budget : {total_pg_budget} (next power of 2)")
    print(f"{'='*55}")

    if args.pools:
        total_pct = sum(int(p.split(":")[1]) for p in args.pools)
        print(f"\n  Pool allocation (total {total_pg_budget} PGs):\n")
        print(f"  {'Pool':<20} {'Share':>6}  {'Raw PGs':>8}  {'Assigned':>10}")
        print(f"  {'-'*20} {'-'*6}  {'-'*8}  {'-'*10}")
        for pool_spec in args.pools:
            name, pct_str = pool_spec.split(":")
            pct = int(pct_str)
            raw = total_pg_budget * pct / 100
            assigned = floor_power_of_2(max(1, int(raw)))
            print(f"  {name:<20} {pct:>5}%  {raw:>8.1f}  {assigned:>10}")

        if total_pct != 100:
            print(f"\n  WARNING: pool percentages sum to {total_pct}%, expected 100%")

    print()
    print("  NOTE: When adding OSDs, recalculate and increase pg_num:")
    new_osds = args.osds + 2
    new_budget = calculate(new_osds, args.replica, args.per_osd)
    print(f"    After +2 OSDs ({new_osds} total): budget = {new_budget}")
    print(f"    ceph osd pool set rbd-pool pg_num {new_budget // 2}")
    print()


if __name__ == "__main__":
    main()
