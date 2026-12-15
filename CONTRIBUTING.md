# Contributing

Bug reports, fixes and small improvements are welcome. For a new feature, please open an issue first: this is a starter people build on, so it stays small, and a feature belongs here only if most apps would need it.

## Set up

```bash
bin/setup
```

See the [Quick start](README.md#quick-start) for connecting a model. The tests don't need one.

## Before you open a pull request

```bash
bin/ci
```

It runs the style, security and test checks that GitHub runs. Please also:

- add a test that fails without your change;
- script model replies with `RubyLLM::TestHelper`, so tests never call a model;
- look records up through `Current.user`, so one user can't reach another's data;
- keep what people write out of the logs;
- update the README or `docs/` when behavior changes.

Found a security problem? Don't open an issue; see [SECURITY.md](SECURITY.md).

By contributing, you agree that your work is released under the [MIT License](LICENSE).
