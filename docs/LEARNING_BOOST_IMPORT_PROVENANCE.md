# Learning Boost import provenance and Mac application boundary

## Verified source

- Public source: <https://github.com/bilalalissa/LLM-Agent-Learning-Boost>
- Imported ref: public `main`
- Imported commit: `4087e64ed81a25c8e76056890b75c13123f16d2e`
- Imported tree: `055816a1fddf9629128d016a3b0139f21926c064`
- Destination: `Integrations/LearningBoost/`
- Method: full-history Git subtree import

The original working branch had a deleted public branch ref. Its tip, `f12fcbe1570fa82b942ff6be8eb729fde8c8bb8b`, is an ancestor of public `main`. Both commits resolve to the same tree, so selecting public `main` provides current public provenance without changing any imported file.

The required timestamped recovery backup and verification manifest are intentionally kept outside this repository. The local backup is self-contained and is not published.

## Import safety and licensing

The source working tree was clean before backup and import. The tracked current tree and history were checked for credential signatures, private keys, prohibited environment files, vault/runtime data, databases, signing material, application-support content, and local build artifacts. No real secret or prohibited data was found. A token-shaped value in historical tests is a deliberate test fixture.

Only Git-tracked source was imported. Ignored build output and any local runtime content were not copied. Developer-specific absolute path examples were normalized in the current imported tree after the subtree import.

The original MIT license is retained at `Integrations/LearningBoost/LICENSE`. Source history, authorship, and attribution remain reachable through the subtree merge.

## Imported Mac application record

- Product name: `LLM Agent Learning Boost`
- Native source target: `native/macos/LLMWikiAgent/Sources/LLMWikiAgent/main.swift`
- Build entry point: `scripts/build_macos_app.sh`
- Build/run entry point: `script/build_and_run.sh`
- Executable: `LLMAgentLearningBoost`
- Bundle identifier: `local.llmagent.learningboost`
- Imported version/build: `0.1.1` / `2`
- Minimum macOS: 13.0
- Bundle output: `build/macos/LLM Agent Learning Boost.app`
- Normal installation: `~/Applications/LLM Agent Learning Boost.app`
- Compatibility launch path: `/Applications/LLM Agent Learning Boost.app` symlink

### Signing boundary

The build script compiles one AppKit executable and embeds the Node learning agent under `Contents/Resources/agent/`. It signs the completed application bundle using `CODE_SIGN_IDENTITY` when provided, otherwise the SHA-1 identity hash of the first available Apple Development certificate, and otherwise ad-hoc signing. Selecting by hash avoids ambiguity when Keychain contains renewed certificates with the same display name. No imported entitlement file is present. The installer signs the installed bundle again using the same identity selection boundary.

### Startup model

The AppKit application owns the menu bar item, native window, and `WKWebView`. At launch it creates or repairs local configuration, restores user-approved vault access, then starts the embedded `src/server.mjs` Node process on loopback port 8789. The app supervises that child process and loads its local UI into the web view. Start-at-login is controlled by `SMAppService.mainApp`; the legacy installer preserves an existing login preference while replacing older login items.

### Source layout

- `native/macos/LLMWikiAgent/`: AppKit host and app resources.
- `src/`: local server, ingest, learning, provider, capture, and export implementation.
- `test/`: Node test suite.
- `scripts/`: build, install, icon, and release tooling.
- `script/build_and_run.sh`: deterministic kill, build, launch, debug, log, telemetry, and process-verification entry point.
- `docs/`: Learning Boost operating, privacy, provider, and development documentation.
- `extension/arc-clipper/`: optional browser capture extension.

## Phase 17 renewal-host decision

Phase 16 records this boundary but does not merge renewal behavior. In Phase 17, the development-only renewal engine and pairing UI are to move into the single Mac Adaptive Learner application derived from this imported host. The transitional standalone renewal helper may be retired only after configuration, pairing, trusted-device, replay-ledger, audit-history, and login-registration migration all pass acceptance testing.
