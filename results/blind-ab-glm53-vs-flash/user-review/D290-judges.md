# Judges on D290 (read after your own review)

## Judge 1: prefers B

A: {'correctness': 7, 'completeness': 7, 'scope': 6, 'quality': 7}

B: {'correctness': 7, 'completeness': 7, 'scope': 6, 'quality': 7}

Both candidates remove the PATH launcher shims, so plain harnesses now run unsandboxed and `sb` opts into the sandbox. Neither removes the 'unrestricted' mode, which the acceptance notes say should be gone. A adds a `sb <profile> <harness>` shorthand. That matches the user's wording, but it brings special-case parsing around `servers`, completion changes and doc-check changes, which add complexity the request didn't need. B handles the reviewer's later concern: with the shims gone, plain `pi` would lose its wrapper, so B puts the profile bin ahead of the npm prefix on PATH. The reference solved the same problem with an alias, and this was an explicit acceptance point. A leaves plain `pi` resolving to the raw npm CLI. B also adds repo checks that guard against the shims returning. Its PATH reorder is a broader change and the profile count it writes in USAGE ("six") may be wrong, but keeping the wrapper is the deciding acceptance point, so B is preferred.

## Judge 2: prefers A

A: {'correctness': 7, 'completeness': 7, 'scope': 6, 'quality': 7}

B: {'correctness': 7, 'completeness': 6, 'scope': 6, 'quality': 7}

Both candidates remove the PATH launchers and the build-time PATH-order assertion, so a plain harness now runs unsandboxed and `sb <harness>` is the opt-in. Neither removes the `unrestricted` mode, which the acceptance notes want gone. A goes further on the user's stated syntax, "SB and then a profile and then my harness": it adds `sb <profile> <harness>` shorthand and updates the parser, completion, the doc-drift check and the tests to match. That is close to what the user literally asked for, though the `servers` special case adds complexity. B handles the plain-`pi` wrapper issue by reordering PATH so the profile bin comes before the npm prefix. That serves the same purpose as the reference's alias but changes PATH globally, which is a broader change. B also changes the profile count in USAGE (eight to six), an edit nobody asked for. A leaves the `pi` wrapper regression unaddressed, but it delivers the requested command form and has better test coverage, so A is preferred overall.
