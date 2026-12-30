This is a Blood workspace (`workspace.blood` lists member packages). `pkg/playwright` is the library, and `examples` has programs that use it.
Run `blood guide` for syntax/laws, `blood guide std` for typed stdlib signatures, and `blood guide list` for all topics.
Run `blood check`, `blood lint` and `dev/driver.sh run blood test` after edits. Plain `blood test` passes the live tests without running them.

The driver ignores parameters that it doesn't know, without an error. Look up names in `packages/protocol/spec` of the Playwright repository, at the tag that `dev/driver.sh` names, and add a live test for each new call.

When the API or its behavior changes, update `README.md` too. No test covers the code in it.

## Workflows

- Refer to actions and reusable workflows of this repository with `$/`, for example `uses: $/.github/actions/setup-blood`. zizmor refuses `./`.
- Pin all other actions to a commit, with the version in a comment.
- Run `zizmor --persona pedantic .` after edits.
