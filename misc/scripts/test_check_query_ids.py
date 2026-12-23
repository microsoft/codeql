import contextlib
import importlib.util
import io
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock


spec = importlib.util.spec_from_file_location(
    "check_query_ids", Path(__file__).with_name("check-query-ids.py")
)
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)


class QueryIdTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)

    def write(self, repo, path, contents):
        target = repo / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(contents, encoding="utf-8")

    def query(self, repo, path, query_id):
        self.write(repo, path, f"/**\n * @id {query_id}\n */\nselect 1\n")

    def git(self, repo, *args, **kwargs):
        return subprocess.check_output(["git", "-C", str(repo), *args], **kwargs)

    def init_repo(self, name):
        repo = self.root / name
        repo.mkdir()
        self.git(repo, "init", "--quiet")
        self.git(repo, "config", "user.email", "test@example.com")
        self.git(repo, "config", "user.name", "Test")
        return repo

    def commit(self, repo):
        self.git(repo, "add", ".")
        self.git(repo, "commit", "--quiet", "-m", "Fixture")
        return checker.resolve_commit(repo, "HEAD")

    def run_check(self, *args):
        output = io.StringIO()
        with contextlib.redirect_stdout(output), contextlib.redirect_stderr(output):
            result = checker.main(list(map(str, args)))
        return result, output.getvalue()

    def test_metadata_whitespace(self):
        for prefix in (" * ", "* ", "\t*\t"):
            with self.subTest(prefix=prefix):
                self.assertEqual(
                    checker.parse_query_id(f"/**\n{prefix}@id py/example \t\r\n */"),
                    "py/example",
                )
        self.assertIsNone(checker.parse_query_id(" * @id \n * @name Example"))

    def test_nested_src_is_not_a_duplicate(self):
        self.query(self.root, "javascript/ql/src/example/src/Nested.ql", "js/example")
        self.query(self.root, ".codeql/src/Generated.ql", "js/example")
        self.query(self.root, "javascript/ql/test/Test.ql", "js/example")
        self.assertEqual(self.run_check("--repo", self.root)[0], 0)
        self.query(self.root, "javascript/ql/src/Other.ql", "js/example")
        result, output = self.run_check("--repo", self.root)
        self.assertEqual(result, 1)
        self.assertIn("Other.ql", output)

    def test_git_objects_and_private_production_scope(self):
        repo = self.init_repo("upstream")
        reference = self.init_repo("reference")
        self.query(repo, "python/ql/src/Query.ql", "py/example")
        self.query(repo, "python/ql/src/OnlyTest.ql", "py/test-only")
        commit = self.commit(repo)
        self.query(reference, "src/queries/python/Private.ql", "py/example")
        self.query(reference, "src/tests/python/Test.ql", "py/test-only")
        self.query(reference, ".codeql/src/queries/Pack.ql", "py/test-only")
        self.query(reference, "codeql/python/ql/src/Upstream.ql", "py/test-only")
        self.commit(reference)
        # Neither an untracked query nor a changed working copy belongs to the ref.
        self.query(repo, "python/ql/src/Query.ql", "py/changed-working-copy")
        self.query(repo, "python/ql/src/Untracked.ql", "py/example")
        args = ("--repo", repo, "--ref", commit, "--reference-repo", reference)
        result, output = self.run_check(*args)
        self.assertEqual(result, 1)
        self.assertIn("py/example", output)
        self.assertIn("private reference", output)
        self.assertNotIn("Private.ql", output)
        self.assertNotIn("test-only", output)
        self.assertNotIn("Untracked.ql", output)

    def test_pr_scope_includes_additions_modifications_and_renames(self):
        repo = self.init_repo("upstream")
        reference = self.init_repo("reference")
        self.query(repo, "python/ql/src/Query.ql", "py/example")
        base = self.commit(repo)
        self.query(reference, "src/queries/python/Private.ql", "py/example")
        self.commit(reference)
        self.write(repo, "README", "Unrelated change")
        unchanged = self.commit(repo)
        args = ("--repo", repo, "--base", base, "--reference-repo", reference)
        self.assertEqual(self.run_check(*args, "--ref", unchanged)[0], 0)
        self.write(
            repo, "python/ql/src/Query.ql", "/**\n * @id py/example\n */\nselect 2\n"
        )
        modified = self.commit(repo)
        self.assertEqual(self.run_check(*args, "--ref", modified)[0], 1)
        self.git(repo, "mv", "python/ql/src/Query.ql", "python/ql/src/Renamed.ql")
        renamed = self.commit(repo)
        self.assertEqual(
            self.run_check(
                "--repo",
                repo,
                "--base",
                modified,
                "--ref",
                renamed,
                "--reference-repo",
                reference,
            )[0],
            1,
        )
        self.query(repo, "python/ql/src/New.ql", "py/example")
        added = self.commit(repo)
        self.assertEqual(
            self.run_check("--repo", repo, "--base", renamed, "--ref", added)[0], 1
        )

    def test_git_symlinks_are_not_queries(self):
        repo = self.init_repo("upstream")
        self.query(repo, "python/ql/src/Query.ql", "py/example")
        self.commit(repo)
        # Construct a symlink blob without requiring Windows symlink privileges.
        oid = (
            self.git(
                repo,
                "hash-object",
                "-w",
                "--stdin",
                input=b"/**\n * @id py/example\n */\n",
            )
            .decode()
            .strip()
        )
        self.git(
            repo,
            "update-index",
            "--add",
            "--cacheinfo",
            f"120000,{oid},python/ql/src/Link.ql",
        )
        self.git(repo, "commit", "--quiet", "-m", "Symlink fixture")
        base = checker.resolve_commit(repo, "HEAD")
        self.assertEqual(self.run_check("--repo", repo, "--ref", "HEAD")[0], 0)
        self.git(
            repo, "update-index", "--cacheinfo", f"100644,{oid},python/ql/src/Link.ql"
        )
        self.git(repo, "commit", "--quiet", "-m", "Regular query fixture")
        self.assertEqual(
            self.run_check("--repo", repo, "--ref", "HEAD", "--base", base)[0], 1
        )

    def test_private_only_duplicates_do_not_fail_upstream(self):
        self.assertEqual(
            checker.find_duplicates(
                {"src/Public.ql": "py/public"},
                {"src/queries/A.ql": "py/private", "src/queries/B.ql": "py/private"},
            ),
            {},
        )

    def test_invalid_ref_fails_closed(self):
        repo = self.init_repo("upstream")
        with mock.patch.object(
            checker, "resolve_commit", side_effect=ValueError("bad ref")
        ):
            self.assertEqual(self.run_check("--repo", repo, "--ref", "missing")[0], 2)

    def test_public_paths_cannot_inject_workflow_commands(self):
        with mock.patch.object(
            checker,
            "read_git_queries",
            return_value={
                "src/\n::error::injected.ql": "py/example",
                "src/B.ql": "py/example",
            },
        ), mock.patch.object(checker, "resolve_commit", return_value="a" * 40):
            result, output = self.run_check("--ref", "HEAD")
        self.assertEqual(result, 1)
        self.assertNotIn("\n::error::", output)
        self.assertIn("\\n::error::", output)


if __name__ == "__main__":
    unittest.main()
