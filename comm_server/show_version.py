"""Show the design and the version running on KR260."""

import argparse
import sys

from expr_ctrl import ExprCtrl


def describe_build_id(build_id):
    if build_id == "ffffffff":
        return "unknown"
    return f"commit {build_id[:7]}" + ("" if build_id[7] == "0" else " + uncommitted changes")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ipaddr', default='10.3.0.240', help='IP address of KR260')
    args = parser.parse_args()

    version = ExprCtrl(args.ipaddr).get_version()
    if version is None:
        print("The version is not supported (older than 0.2.0)")
        return 1
    print(f"design  : {version['design']}")
    print(f"version : {version['version']}")
    print(f"build ID: {version['build_id']} ({describe_build_id(version['build_id'])})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
