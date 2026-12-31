This is a Blood workspace (`workspace.blood` lists member packages). `pkg/playwright` is the library, and `examples` has programs that use it.
Run `blood guide` for syntax/laws, `blood guide std` for typed stdlib signatures, and `blood guide list` for all topics.
Run `blood check`, `blood lint` and `dev/driver.sh run blood test` after edits. Plain `blood test` passes the live tests without running them.

The driver ignores parameters that it doesn't know, without an error. Look up names in `packages/protocol/spec` of the Playwright repository, at the tag that `dev/driver.sh` names, and add a live test for each new call.

Live tests must not depend on how fast a browser or a machine is. Wait for a condition, or let the test's own server hold an answer back until the test asks for it, as `/go` does in `POPUPS`. Never rely on a fixed delay being long or short enough. CI doesn't retry, so a test that fails now and then is a bug, in the test or in the library: find out which before changing the test.

## Documentation

When the API or its behavior changes, update `README.md` too, also its list of what is missing. No test covers the code in it, so run what you change there.

## Commit messages

Use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/): `<type>(<scope>): <description>`, for example `fix(playwright): send timeouts in the metadata`.

- Types: `feat`, `fix`, `perf`, `refactor`, `test`, `docs`, `build`, `ci`, `chore`.
- Scope: the package the change is in (a directory name under `pkg/`). Leave it out if the change isn't specific to one package.
- Description: imperative mood, starting in lower case, with no full stop at the end.
- Mark a breaking change with `!` before the colon, and explain it in a `BREAKING CHANGE:` footer.

## Workflows

- Refer to actions and reusable workflows of this repository with `$/`, for example `uses: $/.github/actions/setup-blood`. zizmor refuses `./`.
- Pin all other actions to a commit, with the version in a comment.
- Run `zizmor --persona pedantic .` after edits.

## Merging pull requests

Commits are signed, and `main` keeps a linear history. Merge only when asked to, and only once the checks have passed.
Do not use GitHub's merge button or `gh pr merge`: "Rebase and merge" rewrites the commits, which makes their signatures invalid. Fast-forward `main` to the pull request's own commits instead:

```sh
gh pr checks <number> && gh api -X PATCH repos/johnbcodes/playwright-blood/git/refs/heads/main \
  -f sha="$(gh pr view <number> --json headRefOid --jq .headRefOid)" -F force=false
```

GitHub then marks the pull request as merged. Never set `force=true`: if GitHub refuses because this is not a fast-forward, `main` has moved on. Then rebase the branch locally (`git fetch origin && git rebase origin/main <branch>`, which signs the commits again), push it with `git push --force-with-lease origin <branch>`, wait for the checks, and run the command again.
