#!/usr/bin/env python3

import argparse
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys

ID = re.compile(r"^[ \t]*\*[ \t]+@id[ \t]+(\S+)", re.MULTILINE)


def parse_query_id(contents):
    match = ID.search(contents)
    return match.group(1) if match else None


def get_query_id(query_path):
    return parse_query_id(query_path.read_text(encoding="utf-8", errors="replace"))


def is_query(path, reference=False):
    parts = PurePosixPath(path).parts
    return (
        path.endswith(".ql")
        and ".codeql" not in parts
        and (parts[:2] == ("src", "queries") if reference else "src" in parts[:-1])
    )


def git(repo, *args):
    return subprocess.check_output(["git", "-C", str(repo), *args])


def resolve_commit(repo, ref):
    return (
        git(repo, "rev-parse", "--verify", "--end-of-options", ref + "^{commit}")
        .decode("ascii")
        .strip()
    )


def read_git_queries(repo, commit, reference=False):
    entries = git(repo, "ls-tree", "-r", "-z", commit).split(b"\0")
    blobs = []
    for entry in entries:
        if not entry:
            continue
        metadata, raw_path = entry.split(b"\t", 1)
        mode, kind, oid = metadata.split()
        path = raw_path.decode("utf-8", errors="surrogateescape")
        if (
            mode in (b"100644", b"100755")
            and kind == b"blob"
            and is_query(path, reference)
        ):
            blobs.append((path, oid))

    # Read blobs, not checked-out PR files: symlinks and PR programs cannot run.
    queries = {}
    with subprocess.Popen(
        ["git", "-C", str(repo), "cat-file", "--batch"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
    ) as process:
        try:
            for path, oid in blobs:
                process.stdin.write(oid + b"\n")
                process.stdin.flush()
                header = process.stdout.readline().split()
                if len(header) != 3 or header[:2] != [oid, b"blob"]:
                    raise ValueError("Cannot read query blob")
                size = int(header[2])
                if size > 8 * 1024 * 1024:
                    raise ValueError("Query exceeds the 8 MiB metadata scan limit")
                contents = process.stdout.read(size)
                if len(contents) != size or process.stdout.read(1) != b"\n":
                    raise ValueError("Incomplete query blob")
                query_id = parse_query_id(contents.decode("utf-8", errors="replace"))
                if query_id is not None:
                    queries[path] = query_id
            process.stdin.close()
            if process.wait() != 0:
                raise ValueError("Cannot read query blobs")
        finally:
            if process.poll() is None:
                process.kill()
                process.wait()
    return queries


def find_duplicates(queries, reference_queries, changed=None):
    by_id = {}
    for path, query_id in queries.items():
        by_id.setdefault(query_id, []).append(path)
    reference_ids = set(reference_queries.values())
    return {
        query_id: (sorted(paths), query_id in reference_ids)
        for query_id, paths in sorted(by_id.items())
        if (len(paths) > 1 or query_id in reference_ids)
        and (changed is None or any(path in changed for path in paths))
    }


def main(argv=None):
    parser = argparse.ArgumentParser(
        description="Check source query IDs for collisions."
    )
    parser.add_argument("--repo", type=Path, default=Path("."))
    parser.add_argument("--ref", help="Scan this commit as Git data, without checkout.")
    parser.add_argument(
        "--base",
        help="Only report collisions involving queries changed since this base.",
    )
    parser.add_argument(
        "--reference-repo", type=Path, help="Local ciso/codeql-queries Git repository."
    )
    parser.add_argument("--reference-ref", default="HEAD")
    args = parser.parse_args(argv)
    if args.base and not args.ref:
        parser.error("--base requires --ref")

    try:
        changed = None
        if args.ref:
            commit = resolve_commit(args.repo, args.ref)
            queries = read_git_queries(args.repo, commit)
            if args.base:
                base = resolve_commit(args.repo, args.base)
                changed = {
                    path.decode("utf-8", errors="surrogateescape")
                    for path in git(
                        args.repo,
                        "diff",
                        "--name-only",
                        "-z",
                        "--no-renames",
                        "--diff-filter=AMT",
                        base + "..." + commit,
                        "--",
                    ).split(b"\0")
                    if path
                }
        else:
            queries = {
                path.relative_to(args.repo).as_posix(): query_id
                for path in args.repo.rglob("*.ql")
                if not path.is_symlink()
                and is_query(path.relative_to(args.repo).as_posix())
                and (query_id := get_query_id(path)) is not None
            }
        reference_queries = {}
        if args.reference_repo:
            reference_queries = read_git_queries(
                args.reference_repo,
                resolve_commit(args.reference_repo, args.reference_ref),
                reference=True,
            )
        duplicates = find_duplicates(queries, reference_queries, changed)
        for query_id, (paths, in_reference) in duplicates.items():
            print(f"Query ID {query_id!r} is used in multiple queries:")
            for path in paths:
                print(f" - {path!r}")
            if in_reference:
                # This workflow is public; do not expose private paths or source.
                print(" - codeql-queries (private reference)")
        if duplicates:
            print(
                "FAIL: duplicate query IDs found. Please assign these queries unique IDs."
            )
            return 1
        print("PASS: no duplicate query IDs found in the checked scope.")
        return 0
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print(
            f"ERROR: query ID check could not complete ({type(error).__name__}).",
            file=sys.stderr,
        )
        return 2


if __name__ == "__main__":
    sys.exit(main())
