# Notices

Adaptive Learning System is licensed under MIT.

When Learning Boost is imported at the approved integration phase:

- preserve its original MIT license and copyright notices;
- retain source attribution and relevant history;
- document imported paths and revisions;
- do not copy private vault content, runtime data, credentials, or generated user files into this repository.

Third-party dependencies and visual assets must be recorded here with their versions, licenses, and source references before an approved phase is published.

## Phase 04 visual assets

- The Memory Mosaic app icon, its light/dark/tinted variants, its accent colors, and the matching lock mark are original project artwork released with this repository under the MIT License. Reproducible SVG masters and provenance are recorded in `Design/AppIcon/README.md`.
- The review images under `Design/AppIcon/Concepts/` were generated on 2026-07-19 with OpenAI's built-in image generation tool as composition and visual-identity studies. They are retained for design provenance and are not shipping sources. No third-party image or logo was supplied or copied.
- In-app semantic icons use Apple SF Symbols by name through platform APIs. SF Symbols artwork is not redistributed; its use remains subject to Apple's platform and SF Symbols terms.

## Development tooling

- XcodeGen 2.44.1 (MIT License, <https://github.com/yonaskolb/XcodeGen>) generates `AdaptiveLearningSystem.xcodeproj` from `project.yml`. XcodeGen is not linked into or distributed with the application.

## Phase 16 Learning Boost import

- LLM Agent Learning Boost was imported with Git history from <https://github.com/bilalalissa/LLM-Agent-Learning-Boost> public `main` commit `4087e64ed81a25c8e76056890b75c13123f16d2e`.
- Its source is retained under `Integrations/LearningBoost/`.
- The imported project is Copyright (c) 2026 Bilal Alissa and licensed under the MIT License retained at `Integrations/LearningBoost/LICENSE`.
- The import provenance, safety audit, and Mac application boundary are recorded in `docs/LEARNING_BOOST_IMPORT_PROVENANCE.md`.

## Phase 05 platform components

- SQLite is linked from Apple's iPadOS system SDK as `libsqlite3.tbd`; no SQLite source or binary is redistributed by this repository.
- CryptoKit and Security framework APIs provide authenticated record encryption, secure random generation, and device-only Keychain storage. They are Apple platform components and are not redistributed third-party dependencies.
