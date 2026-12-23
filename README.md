<h1 align="center">🧪 roblox-with-swe</h1>

<br>

<h3 align="center">A Roblox game built like a software project.<br>Code, tests, collaboration, and releases—explored on Linux</h3>

<p align="center">
  <a href="https://github.com/Petri-Hub/roblox-with-swe/actions/workflows/publish.yml"><img alt="Publish" src="https://github.com/Petri-Hub/roblox-with-swe/actions/workflows/publish.yml/badge.svg?branch=staging" /></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/github/license/Petri-Hub/roblox-with-swe" /></a>
  <img alt="Time spent" src="https://img.shields.io/endpoint?url=https%3A%2F%2Flab-wakapi.petri.zip%2Fapi%2Fcompat%2Fshields%2Fv1%2FPetri%2Fproject%3Aroblox-with-swe%2Finterval%3Aall_time&label=time%20spent&logo=wakatime&logoColor=white&color=blue&cacheSeconds=3600" />
</p>

<br>

## About

> **TL;DR:** a proof of concept for bringing software engineering to Roblox on Linux: source-controlled places, linting, automated regression tests, Git Flow, playtest previews, and eventually staging and production releases. Friends will build together through branches and reviewed pull requests, using Discord to discuss ideas and ask an agent to help implement them. That agent will be a new Hermes profile in my personal agent pepper, running in my homelab and contributing through the same tests and review process. This game is the first place to try that shared workflow.

## Play the game

- [Staging playtest](https://www.roblox.com/games/112768229129661) receives changes merged into `staging`.
- [Production game](https://www.roblox.com/games/138015860615681) receives changes merged into `production`.

## Contents

- [Play the game](#play-the-game)
- [How it works](#how-it-works)
- [Software engineering in Roblox](#software-engineering-in-roblox)
- [Collaboration](#collaboration)
- [Technologies](#technologies)
- [Work on the project](#work-on-the-project)
- [Roadmap](#roadmap)
- [Repository layout](#repository-layout)
- [Related projects](#related-projects)
- [References](#references)

## How it works

<p align="center">
  <img src="assets/how-it-works.svg" alt="Architecture: a GitHub repository connects to a Linux checkout. Rokit and Wally provide tools and packages; StyLua and Selene check source; Rojo builds or syncs it into Studio through Vinegar. Planned pull requests come from friends and a Hermes profile, while GitHub Actions publishes staging and production places through Roblox Open Cloud." />
</p>

The GitHub repository holds the Luau and world files. On Linux, a local checkout uses Rokit and Wally for tools and dependencies, StyLua and Selene for source checks, and Rojo to build a place or sync it to Studio through Vinegar. The planned path connects friends and the Hermes profile in pepper through pull requests; GitHub Actions runs checks and publishes staging and production places through Roblox Open Cloud.

## Software engineering in Roblox

| Practice | Tool | What it means here |
|---|---|---|
| Source of truth | Git, Luau, Rojo project files, and model JSON | Scripts and the parts of the world we can describe as data live in files that can be reviewed and changed together. |
| Reproducible toolchain | Rokit | The repository pins the versions of Rojo, Wally, StyLua, Selene, luau-lsp, and jest-roblox-cli. |
| Dependency management | Wally | `wally.toml` declares packages; `wally.lock` records the resolved versions. Jest Roblox is already installed as a development dependency. |
| Formatting | StyLua and pre-commit | Luau gets a consistent style before it enters Git. |
| Static analysis | Selene | Linting catches suspicious Luau code without launching the game. |
| Type checking | luau-lsp | Every file in `src/` is checked in strict mode against Roblox's API types, so a wrong property, argument or missing function fails before the game runs. |
| Architecture rules | A Python checker and `architecture.toml` | Every feature stays in its own folder, and a `require` that breaks a boundary or points at nothing fails the check. |
| Regression testing | Jest Roblox and jest-roblox-cli | A separate test place runs the Jest specs, locally through Studio on Linux or remotely through Roblox Open Cloud. |
| Continuous integration and delivery | GitHub Actions and Roblox Open Cloud | Pull requests run formatting, linting, type and architecture checks, builds, and engine tests; merges publish separate staging and production places. |

The tools have different jobs. Rojo moves files into Roblox's DataModel; it does not decide whether the code is correct. Selene checks code without running it; Jest checks behavior by running it. A successful build is therefore only one part of a trustworthy change.

The repository holds a starting point instead of a finished game: a baseplate, a server and a client script that start every feature, and one feature, `core/characters`, that runs setup for each character and cleans up when it leaves. [AGENTS.md](AGENTS.md) explains where new features go.

## Collaboration

<p align="center">
  <img src="assets/collaboration.svg" alt="Proposed four-lane collaboration flow. Friends discuss an idea in Discord; friends or a Hermes agent create a branch and pull request; GitHub Actions checks StyLua, Selene, a Rojo build, and Jest tests; then staging is playtested before a production Roblox release." />
</p>

Friends start with an idea or bug in Discord. A contributor or the planned Hermes profile in pepper turns the agreed change into code on a branch and opens a pull request. GitHub Actions checks formatting with StyLua, lint with Selene, types with luau-lsp, the architecture rules, the Rojo build, and the Jest tests. Passing changes reach a staging place for playtesting before a production release.

## Technologies

<table align="center">
  <tr>
    <td align="center" width="112"><a href="https://create.roblox.com/docs/studio"><img src="https://cdn.simpleicons.org/robloxstudio" width="42" height="42" alt="Roblox Studio" /><br>Roblox Studio</a></td>
    <td align="center" width="112"><a href="https://luau.org/"><img src="https://cdn.simpleicons.org/luau" width="42" height="42" alt="Luau" /><br>Luau</a></td>
    <td align="center" width="112"><a href="https://vinegarhq.org/Vinegar/Installation.html"><img src="https://raw.githubusercontent.com/vinegarhq/vinegar/master/data/icons/vinegar.svg" width="42" height="42" alt="Vinegar" /><br>Vinegar</a></td>
    <td align="center" width="112"><a href="https://rojo.space/docs/v7/"><img src="https://api.iconify.design/material-icon-theme/rojo.svg" width="42" height="42" alt="Rojo" /><br>Rojo</a></td>
    <td align="center" width="112"><a href="https://github.com/rojo-rbx/rokit"><img src="https://api.iconify.design/catppuccin/rokit.svg" width="42" height="42" alt="Rokit" /><br>Rokit</a></td>
    <td align="center" width="112"><a href="https://wally.run/"><img src="https://wally.run/favicon.ico" width="42" height="42" alt="Wally package manager" /><br>Wally</a></td>
  </tr>
  <tr>
    <td align="center" width="112"><a href="https://github.com/JohnnyMorganz/StyLua"><img src="https://api.iconify.design/catppuccin/stylua.svg" width="42" height="42" alt="StyLua" /><br>StyLua</a></td>
    <td align="center" width="112"><a href="https://kampfkarren.github.io/selene/"><img src="https://api.iconify.design/mdi/text-box-check-outline.svg?color=%239198A1" width="42" height="42" alt="Linting icon" /><br>Selene</a></td>
    <td align="center" width="112"><a href="https://pre-commit.com/"><img src="https://cdn.simpleicons.org/precommit" width="42" height="42" alt="pre-commit" /><br>pre-commit</a></td>
    <td align="center" width="112"><a href="https://roblox.github.io/jest-roblox/"><img src="https://cdn.simpleicons.org/jest" width="42" height="42" alt="Jest" /><br>Jest Roblox</a></td>
    <td align="center" width="112"><a href="https://git-scm.com/docs"><img src="https://cdn.simpleicons.org/git" width="42" height="42" alt="Git" /><br>Git</a></td>
    <td align="center" width="112"><a href="https://docs.github.com/"><img src="https://cdn.simpleicons.org/github/9198A1" width="42" height="42" alt="GitHub" /><br>GitHub</a></td>
  </tr>
</table>

## Work on the project

### Requirements

- [Git](https://git-scm.com/install/) to clone and contribute to the repository.
- [GNU Make](https://www.gnu.org/software/make/#download) to run the project commands.
- [Rokit](https://github.com/rojo-rbx/rokit#installation) to install the pinned development tools.
- [curl](https://curl.se/download.html) to download Roblox's API types and, on Linux, the Jest Studio plugin.
- [pre-commit](https://pre-commit.com/#installation) to enable the formatting hook.
- [Roblox Studio](https://create.roblox.com/docs/tutorials/curriculums/studio/install-studio), or [Vinegar](https://vinegarhq.org/Vinegar/Installation.html) to run Studio on Linux.
- [Rojo Studio plugin](https://create.roblox.com/store/asset/13916111004) for live syncing with Studio.

### Installation

From the repository root:

```bash
# Install the tool versions pinned in rokit.toml.
rokit install

# Install the dependencies declared in wally.toml, with their types.
make packages

# Enable automatic Luau formatting when committing.
pre-commit install

# On Linux, install the matching Jest plugin in Vinegar's Studio.
bash scripts/install-jest-plugin.sh

# On Linux, let Vinegar's Studio read the places built in this folder.
flatpak override --user --filesystem="$PWD" org.vinegarhq.Vinegar
```

Restart Studio after the last two commands.

### Starting a game from this repository

1. Copy the files into a new repository, then replace `roblox-with-swe` with the game's name in `default.project.json`, `test.project.json` and `wally.toml`, and run `make packages`.
2. Create the staging and production experiences on Roblox, and set the universe IDs, place IDs and Open Cloud keys listed in [`.env.example`](.env.example) on GitHub.
3. On GitHub, the publishing values belong to the `staging` and `production` environments, as `ROBLOX_UNIVERSE_ID`, `ROBLOX_PLACE_ID` and `ROBLOX_OPEN_CLOUD_API_KEY`. The `JEST_` ones belong to the repository.
4. Follow the installation steps above in the new folder.

### Coding

```bash
# Edit the files in src/ and save your changes.

# Format Luau source files.
make format-apply

# Check Luau source files with Selene.
make lint

# Check the types in src/ against Roblox's API.
make typecheck

# Check that features stay separate and every require resolves.
make check-architecture

# Sync changes to Studio through the Rojo plugin.
make serve
```

### Building

```bash
# Build the development place in dist/.
make build

# Build the staging place file in dist/.
make build-staging

# Build the production place file in dist/.
make build-production
```

To view the place in Roblox Studio, open a built `.rbxlx` file or run `make serve` and connect the Rojo Studio plugin to its server URL.

### Testing

```bash
# Run the specs in Lune, without Studio or the engine.
make test

# Play the game in Studio and report errors and screenshots (see AGENTS.md).
make playtest

# Run the Jest regression tests through Vinegar.
make test-on-system

# Run the same tests in Roblox Open Cloud, without Studio.
make test-on-ocale
```

`make test-on-system` builds the test place from the current working files, launches Studio through Vinegar, runs Jest, prints the result, and closes Studio. The test place includes Wally's development packages, so run `make packages` first. Studio opens a window during the run.

## Roadmap

What is working now:

- ✅ Pin the local toolchain with Rokit.
- ✅ Build a place from source files and sync it into Studio with Rojo.
- ✅ Run Roblox Studio through Vinegar on Linux.
- ✅ Describe a small piece of the world as a Rojo model JSON file.
- ✅ Format Luau with StyLua and run it from pre-commit.
- ✅ Lint Luau with Selene.
- ✅ Check types in strict mode with luau-lsp.
- ✅ Add Wally and lock Jest Roblox as a development dependency.
- ✅ Organize the code by feature and check its boundaries.
- ✅ Build a separate Rojo test place for the Jest specs.
- ✅ Run Jest from a Linux terminal with jest-roblox-cli and Vinegar.
- ✅ Run Jest through Open Cloud with a dedicated test place.
- ✅ Run formatting, linting, type and architecture checks, builds, and engine tests in GitHub Actions.
- ✅ Publish separate staging and production places through the Roblox API.
- ✅ Build roblox-assets-mcp for Creator Store search and download URLs.

## Repository layout

```sh
.
├── .github/
│   └── workflows/
│       ├── quality.yml          # format, lint, types, architecture, build, and Jest checks
│       └── publish.yml          # build and publish staging and production places
│
├── assets/
│   ├── collaboration.excalidraw  # editable collaboration diagram
│   ├── collaboration.svg         # collaboration diagram shown above
│   ├── how-it-works.excalidraw  # editable workflow diagram
│   └── how-it-works.svg         # workflow diagram shown above
│
├── src/
│   ├── client/                  # client-side Luau
│   ├── server/                  # server-side Luau
│   └── shared/                  # config and pure functions for both sides
│
├── tests/                       # Jest regression specs
├── scripts/                     # Vinegar scripts and the architecture checker
│
├── AGENTS.md                    # code map and rules for agents and people
├── architecture.toml            # architecture rules
├── default.project.json         # files mapped into the Roblox DataModel
├── test.project.json            # separate place for running Jest tests
├── jest.config.toml             # Jest CLI configuration
├── Makefile                     # local development commands
│
├── rokit.toml                   # pinned development tools
├── wally.toml                   # package declarations
├── wally.lock                   # resolved package versions
│
├── .stylua.toml                 # formatter configuration
├── selene.toml                  # linter configuration
├── .luaurc                      # strict type checking for every file
└── .pre-commit-config.yaml      # formatting hook
```

## License

This repository is licensed under the [MIT License](LICENSE).

## Related projects

| 📦<br>[roblox-assets-mcp](https://github.com/Petri-Hub/roblox-assets-mcp) | 🐦<br>[pepper](https://github.com/Petri-Hub/pepper) | 🧰<br>[lab](https://github.com/Petri-Hub/lab) |
|---|---|---|
| Asset-only MCP server for Creator Store search, previews, and temporary download URLs. | My personal agent; the planned Hermes profile for this project will be documented there. | My homelab, where pepper and the new profile will run. |

## References

- [Roblox Creator Hub](https://create.roblox.com/docs): engine, Studio, and publishing documentation
- [Rojo](https://rojo.space/docs/): file-to-DataModel mapping, building, and live sync
- [Rokit](https://github.com/rojo-rbx/rokit): versioned development tools
- [Wally](https://github.com/UpliftGames/wally): packages, manifest, and lockfile
- [StyLua](https://github.com/JohnnyMorganz/StyLua): Luau formatting
- [pre-commit](https://pre-commit.com/): Git hook setup and configuration
- [Selene](https://kampfkarren.github.io/selene/): Luau linting
- [Jest Roblox](https://roblox.github.io/jest-roblox/): test runner and assertions
- [jest-roblox-cli](https://github.com/christopher-buss/jest-roblox-cli): terminal runner for Studio and Open Cloud
- [Luau LSP](https://github.com/JohnnyMorganz/luau-lsp): editor analysis and Rojo sourcemaps
- [Vinegar](https://vinegarhq.org/): Roblox Studio on Linux
- [Studio testing modes](https://create.roblox.com/docs/studio/testing-modes): playtests and scripted tests
- [Studio command-line interface](https://create.roblox.com/docs/studio/command-line-interface): run a Luau test entrypoint from a terminal
- [Open Cloud API keys](https://create.roblox.com/docs/cloud/auth/api-keys): key creation, permissions, and expiration
- [Open Cloud scopes](https://create.roblox.com/docs/cloud/reference/scopes): the permission each endpoint requires
- [Open Cloud Luau Execution](https://create.roblox.com/docs/cloud/reference/features/luau-execution): engine code execution for automation
- [Place publishing API](https://create.roblox.com/docs/cloud/guides/usage-place-publishing): automated place releases
- [Git](https://git-scm.com/doc): version control for the project
- [Git Flow](https://nvie.com/posts/a-successful-git-branching-model/): feature, release, and hotfix branches
- [GitHub Actions](https://docs.github.com/en/actions): CI and deployment workflows
- [Wakapi](https://wakapi.dev): time tracking for this project and the badge above
