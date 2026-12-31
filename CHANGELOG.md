# Changelog

All notable changes to CubicLM are documented here. This is the **single source of truth** per `docs/multiplatfrom.md` §5.5.3 — Desktop and Android `About → What's New` links open this file's rendered route (or its GitHub URL), they do not keep separate copies.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- **CubicDNS Benchmark (new Toolkit tool)** - native Dart reimplementation of the NETPULSE global DNS benchmark logic (no web code copied, no simulated latencies). Bundled catalogue of 294 unique providers (302 reference rows deduped) across 89 countries and 7 regions with IPv4/IPv6, DoH/DoT/Android Private DNS endpoints, security scores and capability flags. Real DNS-over-HTTPS engine (5 domains/provider, 5 s timeouts, concurrency lanes, progress + stop, single tests, reference 60/30/10 scoring, speed categories) - providers without DoH endpoints report as no-DoH instead of simulated numbers. UI: filterable provider grid with search/capability/region filters and leaders strip, sortable leaderboard, latency/reliability/score charts, interactive world map, provider details sheet (metrics, samples, endpoints with copy, capabilities), network profile (public IP/geo with fallback, IPv6 probes, VPN/datacenter heuristics, resolver guess + diagnostics), and exports (JSON, CSV, Markdown, PDF, share top-3). New `lib/services/cubic_dns_service.dart` + `lib/services/dns_bench/` parts, `lib/views/cubic_dns_benchmark_view.dart` + `lib/views/cubic_dns_benchmark/` parts, `test/cubic_dns_service_test.dart` (12 tests) and `test/cubic_dns_view_test.dart` (6 widget tests); full analyze clean.
- **CubicRepository Graph - AI explain/fix + app-theme following** - code inspector, node context sheet and security issues now offer an **Ask AI** action powered by the app-global model switcher (cloud or loaded local model, same strip as chat): the prompt carries the full repository tree summary, the target file with secrets masked, its imports/used-by neighbours and findings, so the model can explain any file in context or propose a security fix (verified on-device against the configured cloud model). The graph page now defaults to a **Follow App** theme that tracks CubicLM's light/dark mode and personalized accent instead of forcing dark, with readable app-bar foregrounds in both modes. Also fixes the initial fit placement (canvas-coordinate fitting + pending-fit after first layout), double-tap-to-open via manual timing detection, the customize-sheet bottom overflow, light-mode washed-out chips, and camelCase hardcoded-credential detection (`adminPassword:`). 37 repo-graph tests (AI prompt masking/truncation, switcher sheet errors, tap-select + double-tap, followed-app-theme) + full analyze clean; on-device verified on Redmi K20 Pro.
- **CubicRepository Graph (new Toolkit tool)** - native Dart reimplementation of the RepoGraph web app (git2hub.vercel.app) logic, no web code copied. Load any public GitHub repository (URL / `owner/repo` / `/tree/<branch>`, main->master fallback, rate-limit countdown, private/404/empty errors, 200-text-file cap) or import local folders/files fully on-device, plus a bundled demo project. Parses JS/TS, HTML, CSS, Python, PHP, Go, Rust and Dart dependencies; detects entry points, BFS order, circular dependencies, orphans, tests, configs, complexity scores, clusters, code notes, CI workflows, env keys and duplicates. Custom-painted graph with 5 layouts, 13 shape arrangements, 5 edge styles (incl. animated pulse/chain), 6 background patterns, 17 themes, 6 colour-by modes, 8 filters, tap-select dimming, mini-map with viewport + tap-to-centre and presentation mode. Intelligence panel (Architecture + Security), secret scanner (API keys/tokens/webhooks/DB URLs/hardcoded credentials/private keys/sensitive files, placeholder + ignored-dir filtering, masked reporting, severity grouping, manual fix guides, copyable AI fix prompts, full report export), code inspector with highlighted security/note lines, issue navigation and history, node context sheet (imports/used-by/copy path/GitHub URL), developer profile, guide, and exports (PNG, SVG, PDF, JSON, Markdown). New `lib/services/cubic_repo_graph_service.dart` + `lib/services/repo_graph/` parts, `lib/views/cubic_repo_graph_view.dart` + `lib/views/cubic_repo_graph/` parts, `test/repo_graph_service_test.dart` (22 tests) and `test/repo_graph_view_test.dart` (7 widget tests with mocked GitHub client).
- **TextProcessing Toolkit (new Toolkit tool)** - complete on-device port of the TextProcessing Toolkit web app: all 165 tools across 14 categories (core text tools, extractors, Crypto & Security, Dev Tools, Converters, Web, Images & Videos, Development, Network, Math, Measurement, Data, Advanced). Native Dart engines with a declarative catalog (`lib/services/text_processing_toolkit_service.dart` + part files), a searchable browser and generic workbench (`lib/views/text_processing_toolkit_view.dart`), plus dedicated screens for the chronometer, camera recorder, text/HTML editors, pixel picker, emoji picker, palette collection and scientific calculator. CryptoJS-compatible OpenSSL-format AES/TripleDES/RC4/Rabbit encryption, bcrypt, RSA key generation, BIP39 (bundled wordlists in `assets/tpt/`), TOTP, QR/barcode generation, palette/image tools, PDF preflight + imposition + zine imposition, subnet/MAC/IBAN helpers and a symbolic algebra/graph engine. Covered by `test/text_processing_toolkit_test.dart` (catalog completeness, representative vectors per domain, browse/search/run widget test).
- **TextProcessing Toolkit - per-tool files + audit improvements** - every one of the 165 tools now lives in its own file (`lib/services/text_processing_toolkit/tools/<slug>.dart`, fields + runner together; domain files keep dispatch + shared helpers). Audit-driven fixes: friendly one-line parser errors (JSON/XML/number-base/paste-image), empty-input explanatory notes, grammar-fixed file-picker errors, bcrypt hash-format validation, IBAN country name + bank/sort code, MAC EUI-64 link-local derivation, subnet `ip + dotted-mask` input, natural sort mode, slug folding for ø/ł/đ/ð/þ/ı, Unicode word tokenization incl. combining marks (Bengali/CJK words count whole), runaway-output caps (text repeater, symbol multiplier, regex playground) and a 30 MP image decode guard. Palette collection (26 → 41) and emoji picker (→ 140) datasets expanded. Tests: 35 passing incl. 12 new improvement tests.
- **New cloud provider** - TrustedRouter (OpenAI-compatible LLM router at `api.trustedrouter.com/v1`, `vendor/model` IDs like `deepseek/deepseek-v4-flash`). 26 providers total.
- **New cloud provider** - MartLLM (OpenAI-compatible API at `api.martllm.com/v1` for text, image, video, music and speech models, `maker/model` IDs like `deepseek/deepseek-v4-flash`). 27 providers total.
- **New cloud provider** - AI API (aiapi.network) (OpenAI-compatible API at `api.aiapi.network/v1` for models from several labs, bare model IDs like `deepseek-v4.1-flash`). 28 providers total.
- **CubicType Speed Checker — live rolling speed, anti-cheat guards and custom passages** - the present car now follows a 3 s rolling window (`LiveSpeed`) instead of the whole-run average, so it reacts to bursts and coasts to a stop when you pause; the stats card shows **Live now** next to **Net speed**. Pasting is rejected (`isBulkInsert`), leaving the app mid-warm-up resets the engine and leaving mid-run finishes and saves the run, the last word is judged when a run ends, records can be cleared only after confirmation, and the passage picker gains **Custom passage…** (12–1200 chars, validated). Record book now lists recent runs. Info sheet updated to match. New `lib/services/typing_speed/typing_speed_live.dart`.
- **CubicType Speed Checker (new Toolkit tool)** - a typing race instead of a plain speed test. Type a passage and four cars run on one track: your present run, your past record, your lowest record and your best record. The engine must be started by typing: warm-up counts READY → 1 → 2 → 3 with smoke from the silencer, each stage needs continuous keystrokes, and stopping anywhere inside the countdown stalls the engine and cancels the test (no idle "lowest speed" records). Live stats show WPM, raw speed, accuracy, score, words per second / millisecond / nanosecond, sentences typed, and every wrong keyword (expected vs typed). Wrong keywords and wrong sentences cut both car speed and score. Presets swap vehicle and environment: Analog Meter (basic clock-hand meter), Car (night highway), Bike (dirt trail) and Plane (sky + runway). Records persist on device (≥10 words and ≥3 s required) and an info sheet documents the plan, rules and limits. New `lib/services/typing_speed_service.dart`, `lib/views/typing_speed_view.dart` and `test/typing_speed_service_test.dart`.

## [1.20.0+30] - 2026-12-24

### Added
- **New cloud provider** - Opper (European AI gateway, OpenAI-compatible at `api.opper.ai/v3/compat`, bare pool IDs like `claude-sonnet-4-6`). 24 providers total.
- **New cloud provider** - Hopscotch (OpenAI-compatible LLM router at `api.hopscotchlabs.ai/v1`, pinned `provider/model` IDs like `z-ai/glm-5.3`). 25 providers total.
- **Agent Workspace — real agentic runs (OpenCode/Claude Code parity)** - multi-turn chats keep their transcript, cloud runs use native tool calling (OpenAI-compatible, Anthropic, Google) against the real project directory with approval-gated tools, MCP tools, plan mode, checkpoints and per-file undo. The embedded Terminal is the same Termux-grade PTY as the Terminal screen, started inside the project folder with one session per project; `!cmd` / `/terminal` push commands to it.
- **Agent Workspace — project import that works on Android** - the folder picker now uses a Storage Access Framework tree copy (no storage permission needed), imports binary files safely, skips VCS/dependency/build output at any depth, and caps imports at 5000 files / 32 MB per file / 1 GB. Desktop keeps the native folder picker.
- **Runtime & Toolchains — bundle verification** - all six `runtime-2026.09` ARM64 bundles re-hashed against the embedded SHA-256 values (core, node, python, android, cpp, php all match). The guest shell and one-shot agent exec now expose `/opt/android`, Gradle 8.7, Temurin 17 and the standard overlay paths (`ANDROID_HOME`, `JAVA_HOME`) so `javac`, `gradle`, `aapt2`, `php`, `clang` work immediately after install. Desktop stacks are detected from PATH instead of downloading ARM64 archives.
- **Agent Workspace — self-correcting edits** - after the agent writes or edits files, a cheap verifier checks JSON, JavaScript (`node --check`), Python (`ast.parse`) and PHP (`php -l`) through the sandbox and feeds failures back into the loop; the model is re-prompted (bounded to two extra rounds) to fix its own mistakes before answering. Verified files are silent; `auto_check` failures show as a red card in the transcript.
- **Agent Workspace — editor and preview upgrades** - the read-only viewer and in-place editor are syntax-highlighted (over 200 KB files fall back to plain text), the editor shows a live Ln/Col + language status bar, `/plan [task]` toggles plan mode or plans one task directly, and a new Preview tab serves the project over loopback with automatic reload on file changes (external links open in the system browser).
- **Agent Workspace — `/lint` and `/test` commands** - `/lint` runs the real syntax verifier (JSON / JS / Python / PHP) across the project; `/test` detects the runner from `package.json`, `pubspec.yaml`, `Cargo.toml`, `go.mod`, `pyproject.toml`, `composer.json` or `Makefile` and runs it through the project-jailed command path instead of hardcoding `npm test`. `/commit [message]` stages and commits through the same path.
- **Agent Workspace — 3-pane desktop layout** - at ≥1200 px the workspace shows Chat, Files/Terminal and Preview side by side (toggle in the app bar returns to tabs); below that the tab layout is unchanged.
- **Smart tool approvals per project** - the approval dialog now offers **This project** next to **All projects**, remembering the grant per workspace path in Hive (`tool_always_allow_by_scope`) so allowing `write_file` in one repo never silently approves it in another.
- **Agent Workspace — automatic context compaction** - when a session's context reaches 85% of the budget, older turns are folded into a `[Prior conversation summary]` message before the LLM call (no extra model request, works offline); the cut never separates a tool result from its assistant turn.
- **Agent Workspace — starter templates and activity banner** - the new-project dialog adds Python and Node sandboxes alongside HTML/React/Flutter, the React ESM template now actually mounts (`src/main.jsx` + `createRoot`), and a slim banner above the tabs shows the current tool activity while you work in Files, Terminal or Preview.
- **Agent Workspace — side-by-side diff and one-click commit** - the diff viewer toggles between unified and paired old/new columns (side-by-side by default in wide dialogs), and the changed-files strip gains a commit button that derives a conventional-commit message from the touched files.
- **System Logs — agent environment diagnostics and a monitoring map** - failed agent tools are now classified: workspace/environment problems the model cannot fix (missing runtime, sandbox/PRoot unavailable, unknown tool, permission or API errors) become ERROR rows in the Agent lane, while model-fixable mistakes stay DEBUG. A new info button in System Logs explains the console and shows an animated, expandable tree of every feature that reports into it.
- **CubicWeb Builder — any framework, on any device** - dev servers now run inside the PRoot guest when the host has no Node (`ProotProcessRunner`), so Vite/Next/Astro/Nuxt/SvelteKit/Angular actually start on Android; PHP (`php -S`, `public/` docroot aware) and Python (Flask or `http.server`) sites get their own adapters. Detection, validation and preview routing cover the new kinds, `Validate build` shares the same pipeline (host or PRoot) and reports the static output dir (`dist`/`build`/`out`/`.output/public`, Angular `dist/<app>` unwrapped).
- **CubicWeb Builder — framework picker expanded** - SvelteKit, Astro, Nuxt, Angular, PHP and Python (Flask) join React (Vite), Next.js and Vue 3 in the framework sheet, each with a file-shape-specific generation brief (`+page.svelte`, `src/pages/index.astro`, `app.vue`, `app.component.ts`, `index.php`, Flask `app.py`) so the model emits a runnable project instead of a React-flavored guess. Every option now shows its real brand logo and color via the `simple_icons` set (Vite, Next.js, Vue, Svelte, Astro, Nuxt, Angular, PHP, Python, HTML5, JavaScript).

- **CubicWeb Builder — generation no longer stalls on tool approvals** - plain generation calls (builder, slides, chat, helpers, ghost completions) no longer advertise `todo_write`/MCP tools. Previously a model could stop mid-build, request a tool and block the pipeline behind an "Allow tool call?" dialog while the preview stayed empty. Tool advertising is now opt-in (`includeTools`) and only the agent loop uses it. The builder also preflights model readiness before creating a project (failed first builds no longer leave a ghost "0 files" project), stream calls have a 90s header + 120s idle timeout, and failures surface as a dismissible error banner plus a snackbar instead of a small caption hidden behind the keyboard.

- **CubicWeb Builder — instant template gallery** - the empty preview tab is now a real home: four offline starter projects (startup landing, portfolio, restaurant, SaaS dashboard) with working navigation, forms, theme toggle and CSV export; recent projects reopen in one tap; a model-readiness card links straight to the model switcher. "Preview unavailable" is replaced with a retry action when a project exists but its local server stopped. New `lib/utils/web_templates.dart` + `test/cubicweb/web_templates_test.dart`.
- **CubicSlide Maker (renamed from Slide Maker)** - PPTX export now renders every layout the design engine produces instead of falling back to plain bullets: Gamma-style cover, section cards with ghost numerals, icon grids, big-number stats, split image+text, full-bleed images with overlay, numbered process steps, real tables (header + cells were dropped before), timeline steps and comparison column headings. New `test/slides/pptx_export_test.dart` decodes the generated OpenXML per layout to prove the content survives. The deterministic design pass is now actually applied after outline/direct/template generation, PPTX import and restyle (it was dead code), and PDF export produces real 16:9 slide pages with the deck theme instead of a markdown dump (`lib/utils/slide_pdf.dart`, `test/slides/pdf_export_test.dart`).
- **CubicSlide Maker - Gamma-grade per-card pipeline, real imagery and QA loop** - generation now follows the architecture Gamma publishes (split jobs, design-first templates, deterministic checks over model taste): the outline is a locked contract (intent, key points, image query, per-card layout, reorder/add/edit), each card is generated in its own small call with the layout fixed and live "Card n of N" progress, and any card the model fails becomes a deterministic fallback card from the outline (`SlideDesignPass.fallbackSlideFromOutline`) instead of a hole or a drifted count. The previously dead `cardSystemPrompt`/`cardUserPrompt`, `genStage`, `SlideDesignPass.audit`/`applyAuditFixes` and the `Auto/AI/None` image mode are now wired: regenerate/refine/transform run on the locked-layout card prompt and keep the slide's photo + license credit; **AI Audit** applies structured trim/relayout/shorten-title fixes; **Polish** runs the design pass + auditor; post-generation QA reports remaining notes. Imagery is real: Auto resolves Openverse stock photos (downloaded, normalized, credited — `StockImageService`, previously unused) with Stable Diffusion fallback, `Find Stock Photo` no longer returns one hardcoded Unsplash URL for every slide, and a new Images tab in the style sheet picks the strategy. Theme presets now keep their card/background/decor tokens (applyThemePreset rebuilt them away). New `test/slides/design_engine_test.dart`.
- **CubicSlide Maker - slide size, text amount, paste-in-text and editable preview** - before generating, the + sheet now asks the same questions Gamma's prompt editor asks: **Slide size** (Fluid / Traditional 16:9 / Tall 4:3 — canvas, PPTX `screen4x3` page size and PDF page size all follow the choice), **Amount of text** (Minimal / Concise / Detailed / Extensive — drives prompt guidance, per-layout point budgets and audit density ceilings, so decks stop coming out thin), and **Paste text…** with Generate / Condense / Preserve-exact modes and `---` slide-by-slide control (preserve builds the deck verbatim with no model call). Decks now persist (debounced autosave to `slide_deck_store.dart`, photos included) and reopen from a Recent decks list on the home screen. Preview editing is fixed: tapping a free-layout box (or double-tapping a normal preview) opens the editor; the editor now starts from each layout's real fields and writes them back (stats `Value: Label`, steps `Label: detail`, table CSV rows — edits to those slides previously did nothing), and free-layout seed positions no longer overlap the image box.
- **CubicSlide Maker - team/pricing/faq/showcase layouts, Brand Kits, presenter tools and PNG export** - four specialized layouts (Team/Profile grid, Pricing plans, FAQ Q&A, Product Showcase) now work end to end: model schemas + generation prompts, canvas renderers, design-pass budgets/normalization, editor fields, PPTX/PDF/HTML exports (previously they degraded to bullet lists outside the canvas, and the canvas builders themselves were spliced inside `_cardBox` with a missing `_headerBlock` — restored). **Smart icons** are matched from each bullet's keywords (revenue → dollar-sign, secure → shield, …) instead of blind rotation. The refine dialog gains one-tap copilot actions (Shorten / Elaborate / Punchier / Fix grammar / Translate Bangla/English). **Brand Kits**: save the current look (palette, fonts, design tokens, logo) as a named custom theme, persisted across restarts, with heading/body font pickers. **Voice outline** turns speech into an outline in one flow, and **CSV charts** import a bar chart from a CSV file that can be re-read in place when the data changes (Google Sheets sync is not included). Presenter mode gains a visual next-slide thumbnail, laser pointer trail, fade transitions and TTS voice-over of the speaker notes (Bangla-aware). The dead hardcoded `DiagramPainter` is replaced by a real Mermaid flowchart parser/renderer (PPTX/PDF carry the editable source). Exports gain a **PNG slides (.zip)** option rendered from the exact PDF pages. New tests in `test/slides/design_engine_test.dart` + `deck_store_test.dart` (icons, FAQ/pricing normalization, brand-kit round-trip, CSV parsing, new-layout PPTX).
- **CubicSlide Maker - searchable icon/shape picker and animation timeline** - the slide toolbar gains an **Icons & Shapes** picker with live search over the full bundled Lucide catalog (1191 icons, `lib/utils/lucide_catalog.dart`, generated from the vendored package; any reasonable spelling resolves) with per-point assignment plus one-tap smart-match, and a Shapes tab (rect/circle/triangle/diamond/star/arrow/hexagon in 8 colors) that appends decorative shape elements rendered on canvas and exported as native PPTX autoshapes / PDF shapes. An **Animation timeline** panel sets per-element entry animations (Title/Body/Image × None/Fade/Slide Up/Zoom) with a 0–600ms stagger, persisted on the slide and played in Present mode (free-layout boxes animate per element; standard layouts animate as one block); its Preview button opens Present at that slide. The previously hardcoded fake `DiagramPainter` (same stock diagram for every input) is now a real Mermaid flowchart parser/renderer wired into the process layout. Note: the parallel canvas edit had spliced the new layout builders inside `_cardBox` with `_headerBlock` undefined — restored so the tree builds again.
- **CubicSlide Maker - image-to-slide, linked Google Sheets, pen/laser present tools and native PPTX charts** - **Image to slide…** turns a photo of a chart/table/flowchart into an editable native slide via the vision model (chartData / tableData / Mermaid / bullets). **Google Sheet chart…** imports a shared/published sheet's CSV export as a linked chart that re-reads on refresh (same machinery as local CSV). Presenter mode gains a **pen** for live ink on the current slide (strokes persist per slide, with clear-ink), alongside the laser pointer. PPTX donut charts are now native `blockArc` segment shapes and line charts are connector + point shapes — all editable in PowerPoint — instead of a labeled text list. The HTML export gained team/pricing/faq sections. Tests updated (`test/slides`): native-donut/line XML, sheet-URL normalization, catalog and animation round-trips.
- **CubicApp Builder - real on-device builds** - after generating a project, **Build APK on this device** stages it in app-private storage and runs `gradle :app:assembleDebug` inside the PRoot runtime (JDK 17, Gradle 8.7, android.jar API 34, build-tools). The log sheet streams status and on success offers **Install on this device** (PackageInstaller) and Share APK. Templates now pin AGP 8.3.2 / Kotlin 1.9.24, target API 34, keep the root build file free of `android {}`, and cap Gradle at 1 GB heap.
- **CubicApp Builder - offline starters, saved projects and chat-driven edits** - tapping a template now creates a complete, buildable Android project instantly (no AI key), including the previously AI-only `AI Generate` path. Projects persist in app-private storage with a unique `applicationId` each and reopen from a Recent projects list (`lib/services/cubicapp/cubicapp_project_store.dart`). Chat is now iterative: the model receives the current sources and returns only changed files, with a three-stage parser (strict JSON → lenient JSON that tolerates raw newlines/unescaped quotes → markdown fences / bare Kotlin). Generation preflights model readiness without clearing the typed prompt, shows live streamed character counts, can be stopped without touching files, and reports failures in a dismissible banner + snackbar. A Console tab holds the Gradle log with Build/Retry, Install and Share (APK or AAB via `:app:bundleDebug`), the preview gains identity and "artifact ready" cards, files can be edited in place, and every helper sheet (manifest, assets, Room, Retrofit, Firebase, tests, privacy) autosaves. The chat composer now matches CubicWeb Builder's ask bar — a rounded card with the text field on top and, underneath, the attach button, a live **model pill** (tap to switch cloud/local models mid-conversation, same `showModelSwitcherSheet` as chat) showing the current model name, a template · file-count context chip, the live streamed-character counter, and a stop/send CTA. New `test/cubicapp/templates_offline_test.dart` + `project_store_test.dart`.
- **System Logs — Saved Files covers app cache too** - the tab now lists temporary/cache files (share staging, previews, partial downloads, converted documents) alongside exports, grouped as `App Cache/<subfolder>` with their real on-disk parent path; the same per-file open/share/delete, mark-all and bulk actions work on them.
- **CubicDocuments Converter** - a new Toolkit workspace with 35 on-device document tools across Organize, Convert, Edit, Security, AI Magic and Automata Theory: merge/split/delete/rotate PDFs; Word/Excel/PowerPoint/OpenOffice ↔ PDF and image ↔ PDF conversions; PDF→Word/Excel/PowerPoint extraction, image scraping, OCR, editing, compression, password protect/unlock and signature pad; AI summaries from the configured model; and a full regex/DFA/NFA solver with NFA→DFA and DFA minimization. Ships a pure dark code-color UI with pick/drop, options, progress, preview, save/share/open results.

- **Personalize now applies app-wide** - the custom accent color, font family and light/dark choice from Personalize resolve everywhere through `Dt.accent` / `appFont()` instead of per-page hardcoding: chat scaffold, app bar, composer and bubbles are tinted by the accent, and CubicDocuments follows the app theme (see Fixed). Editor/code/slide syntax palettes deliberately keep their fixed colors.
- **Chat branch provenance** - branching (or forking) a chat now titles the new chat with the source chat name plus a snippet of the branched message, stores the source link on the session, and shows a tappable "Branched from …" banner at the top of the new chat that reopens the source chat.
- **Follow-up suggestion chips made robust** - suggestions now use a 300-token budget with `<think>` blocks stripped before parsing, tolerant parsing (strict JSON → quoted strings → line/comma fallback), one stricter retry on empty output, attach-by-message-id with a UI refresh, and a `Suggestions: raw=… parsed=…` diagnostic line in System Logs. Previously thinking models burned the old 100-token budget on reasoning and the JSON list was truncated, so chips silently never appeared.
- **CubicAI Text Detector — global model switcher** - the detector screen carries the same model-switcher strip as chat (`showModelSwitcherSheet`), so the detection/humanize judge model can be switched in place; the info sheet gained a prominent honest-limitation warning (no detector can guarantee identical percentages to ZeroGPT/Turnitin, and humanize quality depends on the loaded model).
- **CubicTranslator hardening** - cleaned output now also strips `<think>` reasoning in both final and streaming modes, and the per-chunk token estimate rose to 256–2048 so dense scripts and thinking-model reasoning no longer truncate translations.

### Changed
- **Project-wide per-feature file splits** - large files were split into a small root plus one `part` file per feature (chat message actions and suggestions now have their own parts, as do the detector service/view, terminal emulator models/keys, thinking orb, GGUF engine lifecycle/load/generate/control, and many controllers/views), consolidated into feature subfolders. Behavior is unchanged; verified by `flutter analyze` (0 issues) and the test suite.

### Fixed
- **Chat edit / regenerate / branch silently dead after a generation error** - the generation error path never reset `isLoading`, and edit/retry/branch all guard on it, so they no-opped forever after any failure. `isLoading` is now always reset, and regenerate walks back to the nearest preceding user message instead of assuming the immediately previous message (error/duplicate assistant replies broke it).
- **CubicDocuments always dark** - the converter palette was a fixed dark table; it is now a `ThemeExtension` (`DocInk.of(context)`) registered in `AppTheme`, so every converter screen follows the app light/dark theme and the Personalize accent tints its green.
- **CubicTranslator wrong output** - thinking-model reasoning leaked through cleanup and was shown (and saved to history) as the translation; think blocks are now stripped (see Added). The input toolbar and output header also overflowed (`RenderFlex`) because of 48dp IconButton defaults; tap targets are now 36dp shrink-wrapped and the language label ellipsizes.
- **CubicApp Builder - starters compile and the UI actually reacts** - the WebView/Notes/Todo/Calculator/Quiz templates declared `package <appId>.MainActivity`, which made the launcher activity unresolvable; Notes referenced a `NotesAdapter` that did not exist, Todo/Calculator inflated layouts and view ids that were never generated, Quiz inflated a missing layout, and `recyclerview` was missing from the Gradle dependencies. All starters now ship matching packages, adapters, layouts and ids, verified by tests that cross-check every `R.layout.*` / `R.id.*` reference. Template selection and the app bar also rebuilt nothing (reactive state read outside `Obx`) and the send button never enabled while typing; the body, actions and input are now reactive, and a model switcher opens instead of silently failing when no model is configured. The Files tab no longer greys out in release builds — its tree root was a `const` node whose child list is unmodifiable, so the first inserted path threw (`lib/views/cubicapp/cubicapp_file_tree.dart` + `test/cubicapp/file_tree_test.dart`) — and the app bar title is no longer squeezed to zero width, because the seven action icons now live in a single Project tools menu (which also exposes the module/widget/vector/i18n/refactor, git, CI, crashlytics, ADB and runtime-stream sheets).
- **Runtime & Toolchains - guest ELF loader** - a rootfs upgraded over a pre-usrmerge install, or an overlay shipping `lib/` members, could replace `/lib -> usr/lib` with a real directory. Every PRoot command then failed with `execve("/usr/bin/bash"): No such file or directory`. Core install/readiness and the terminal/agent exec path now merge stale lib contents into `usr/lib`, recreate the link and verify the loader; overlays that ship `lib/` extract through a real directory then merge, so Python's libexpat/readline and the cpp/PHP extras resolve.
- **Runtime & Toolchains - /bin and /sbin recovery** - the php and cpp overlays ship real files under `bin/` (focal coreutils decoys like `/bin/cat`, procps `kill`/`ps`/`tar`). Toybox tar cannot write those through the `bin -> usr/bin` symlink, so it replaced the link with a real directory and `/bin/bash` and `/bin/sh` vanished — the guest shell then died with `'/bin/bash' not found`. The repair now covers all four usrmerge links (`bin`, `sbin`, `lib`, `lib64`) in the Dart and Kotlin paths, and the shell/exec spawns use `/usr/bin/bash` directly.
- **Agent Workspace - project switch** - importing a folder (or switching projects) left the Files and Terminal tabs stale: the panes were built once by the TabBarView and never rebuilt, so the file list stayed empty and the terminal kept its scratch session. Both panes are now reactive to the selected project, and the terminal starts inside the imported folder with a session per project.
- **Agent Workspace - terminal input mirror** - the embedded terminal's hidden input field kept the submitted line forever, so the next command could arrive prefixed with stale characters (`ls` ran as `als`). Submitting a line, `!cmd`, paste and the arrow/editing keys now reset the mirror exactly like the standalone Terminal screen.
- **Runtime & Toolchains — overlay extraction** - the android, cpp and php bundles are packed with a top-level `ubuntu/` prefix while node/python are rootfs-relative; the installer now detects both layouts, so `javac`/`gradle`, `gcc`/`clang` and `php` land inside the guest instead of an unreachable `ubuntu/ubuntu/` tree. Readiness now checks a real binary per stack (plus `proot`/loader for core), and stale nested trees from earlier installs are removed on reinstall.
- **Dynamic Color** - `dynamic_color` 2.x returns `material_ui`'s `ColorScheme`; the app now seeds Flutter's own scheme from the wallpaper primary, fixing the cross-package type error while keeping wallpaper tinting.
- **Checkpoints** - snapshots now include dotfiles, list up to 10,000 files, and prune by a 1 GB per-project byte budget so a large imported repo cannot fill storage with 20 full copies.
- **CubicDocuments Converter** - editor and signature placement now map screen coordinates back to PDF render pixels; split/delete/rotate/image-extraction honor the PDF password; regex `\D`, `\W` and `\S` are true complements and unmatched `(` is rejected; the automata solver keeps its editable table in sync with built/converted/minimized machines and tests the table as edited; OCR bakes all text layers in one save cycle and reports when encryption is dropped from the output; share failures and rejected files are now visible, and PDF-to-image names include the source stem.
- **CubicDocuments Converter - input fields that were silently using the wrong text** - Watermark stamped the AI-summary focus sentence, PDF Redaction searched for that same sentence, and Chat-with-Document / Translate had no input field at all (hardcoded English): each now has its own field (watermark text, redact keyword, question, target language) wired straight to the runner. The Visual Page Organizer advertised rotation but never applied it — pages can now be rotated 90° steps in the grid and the angles are baked into the saved PDF. Legacy `.doc`/`.xls`/`.ppt` files can be picked (content-sniffed: misnamed DOCX/RTF/HTML still open, true binary gets an actionable error), and Chat-with-Document retrieves the most relevant sections of long documents instead of overflowing the prompt. Scanned PDFs (no selectable text) now convert through on-device OCR instead of dead-ending: PDF→Word, PDF→Excel and PDF→PowerPoint fall back to ML Kit recognition, and Compress PDF exposes quality/resolution presets (the output is still guaranteed never to grow).
- **CubicDocuments — secure redaction, paging and OCR safety** - the new **Redact PDF** tool replaces only the affected pages with rasterized, black-boxed pages, so covered text is gone from the content stream while untouched pages keep their text, links, annotations and form fields. The signer now renders the current page on demand with a 3-page cache instead of holding every page in memory. OCR uses script-aware CJK/Devanagari fonts, keeps password-protected inputs encrypted, and supports page-range selection. Extract/delete now remove pages in place so annotations survive, and merge preserves them on the first file.

- **CubicDocuments — editing and conversion depth** - keyword redaction is now secure (matching lines are rasterized away, not merely covered); the new Replace Text tool edits matching lines by flattening only affected pages; OCR can export searchable PDF, Word, Excel or plain text; PDF→PowerPoint gains a high-fidelity visual-page mode; PDF→Word/Excel now reset page gaps correctly and sort extracted rows; PDF to SVG is honestly labelled as text-only SVG export.
- **CubicDocuments — workflow and AI hardening** - PDF Compare now includes page-aligned visual pixel-diff percentages; metadata exposes title/author/subject/keywords; Protect PDF supports print/copy/modify/annotate permissions; Watermark gains opacity, angle, position and font-size controls; new Flatten PDF and Check Signature tools; PDF files over 200 MB are rejected before processing; AI tools can force local-only inference and redact emails/phones/card numbers before cloud calls; the regex solver supports bounded `{m,n}` quantifiers and treats anchors as no-ops under full-string matching.
- **CubicDevice Info — trust, lifecycle and report fixes** - removed fabricated RAM/CPU history seeds; Refresh now re-fetches device/system futures; non-Android platforms show an explicit Android-only telemetry banner; the shared report now includes timestamps, platform, SoC/GPU/tier/battery health, missing-value sentinels, identifier redaction, JSON output and visible share errors. Sampling pauses when backgrounded with an in-flight guard, search matches live values, Dashboard shows threshold diagnostics, and Apps supports search, A–Z/size sort and CSV copy.
- **CubicAI Text Detector & Humanizer** - new Toolkit card with a rainbow 0–100 analog AI/Human meter (animated needle, tick labels, AI%/Human% readout), ensemble detection (stylometric burstiness, AI clichés, transition density, paragraph uniformity, conversational markers + configured local/cloud model judge), two-pass Humanize loop with automatic re-detection, copy/re-analyze actions and a full "How this tool works" info sheet.
## [1.19.0+29] - 2026-11-29

### Added
- **Termux-grade Terminal** - real PTY sessions inside PRoot Ubuntu (`script -qefc`), a custom VT100/xterm emulator (ANSI/256/truecolor, alternate screen, mouse, OSC title, focus, bracketed paste), live resize, the exact Termux 16-color palette on pure black, hardware/IME keys, an extra-key row, multiple sessions, search, transcript/history, and a pipe-backed fallback when PRoot is unavailable. Ships W^X-safe native PRoot, loader, `libtalloc`, and `libandroid-shmem` as `lib*.so` for Android 15 (targetSdk 36), with `.cubiclmrc` providing the Termux prompt, colors, title, and resize watcher. Toolkit UI is unchanged.
- **Agent Workspace — IDE upgrade (OpenCode/Claude Code parity)** - adaptive Chat/Files/Terminal layout (two-pane on desktop ≥840px), chat-style transcript with expandable tool cards showing tool output, collapsed reasoning blocks, @-file mention suggestions in the composer, plan/local mode chips, project file tree with viewer + rename/delete/mention, changed-file diff cards with per-file accept/undo, checkpoint browser with restore/delete, and a project-jailed terminal pane routed through the same risk-classified `run_command` tool the agent uses.
- **Agent Workspace composer — chat-composer parity** - model-switcher pill (same `Switch Model` sheet as chat, local/cloud follows the global mode), `+` Add-to-prompt sheet (camera/photo/file with text extraction; images ride to cloud models as vision input), voice-input mic (STT), Plan/Build chip, and attachment + listening previews above the box.
- **System Logs → Saved Files — every generated file, one place** - the tab now lists all file types (exports, downloads, generated artifacts) from every feature folder, grouped as a tree (feature folder → file type → files) with each file's folder path, size and age. Per-file view/share/swipe-delete plus multi-select (tap, long-press, folder mark-all, top Mark all) with delete-selected and share-selected. Tab label shows the live saved-file count.
- **Settings → Data — auto cache cleanup** - new toggle (off by default) that clears the app's cached/temp data automatically every 1/3/7/15/30 days, with last-cleaned stamp, live cached-size readout and a manual "Clear now" action.
- **Agent Workspace composer — chat-composer parity** - removed the duplicated second address bar that appeared on every loaded page (single top bar for home + browsing) and the floating resource-monitor badge that duplicated the one in the bottom navigation bar (bottom-bar chip keeps the Cubic Booster tap).
- **Tool output in the trace** - `AgentEvent.toolCompleted` and `ToolExecutionRecord` now carry a display-safe args preview + truncated output (local loop 4 KB cap, registry 2 KB cap); cloud runs surface per-tool outputs too.
- **Runtime & Toolchains — three new stacks published** at `runtime-2026.09` (ARM64): C/C++ suite (GCC 9.3.0, Clang 10.0.0, Make 4.2.1, CMake 3.16.3, GDB 9.1, pkg-config — 139 Ubuntu focal debs), PHP runtime (PHP 7.4.3 CLI + Composer 2.2 — 41 debs + phar), Android & JVM (Temurin JDK 17.0.21.1+2 + Gradle 8.7 + android.jar API 34 + static ARM64 aapt2/aapt/zipalign/aidl + d8/apksigner jars — full on-device APK build chain). All stacks flipped `available: true`; full provenance + rebuild recipe in `docs/runtime-bundles.md`, builder at `scripts/build_runtime_bundles.py`, guard validator at `scripts/validate_runtime_bundle.py` (all three bundles verified 0 blocked members).

## [1.18.0+28] - 2026-09-26

### Added
- **Staged update feedback** - Check for updates now shows a live pipeline: spinner + step text, Contact → Compare → Result stepper, and a persistent "Last checked …" outcome caption (no more generic silence).

### Fixed
- **GetX empty-scope warnings** - card chips resolve the device service outside Obx, silencing boot-time improper-use noise in System Logs.
- **Website "What's New" section** - v1.17 highlights, quant/speed FAQs, nav link.

## [1.17.1+27] - 2026-09-26

### Fixed
- **Share sheet dead in release builds** - R8 keep rules for share_plus + FileProvider (debug never minifies, which is why it only broke in the release APK).
- **Share failure visibility** - share errors now log a full System Logs row (exception + size + OS) instead of a bare snackbar.
- **Share fallback** - when the share sheet is unavailable, logs/files save to Downloads with the path shown, so exports always leave the device.
- **CI flake** - fire-and-forget futures guarded (`_unpin` persist, `refreshModels` microtask); CI runs tests sequentially (shared Hive paths on disk made parallel runs flaky).

## [1.17.0+26] - 2026-09-25

### Added
- **Explore Dashboard scope (default landing)** - greeting + date, advanced Active Intelligence (RAM/context percent rings, tier chip, refresh, explainer dialog, room-for-model + quant + fastest-benchmark line, per-load RAM before→after line), downloaded-models framed box with search + Download CTA, usage stats, feature shortcuts.
- **User profile** - mandatory name at first setup (rest skippable), avatar picker (emoji + ring color), profession chips, standalone Profile page (Settings header icon + chat-sidebar identity footer shows avatar + name).
- **Time-based greetings (32)** - morning/afternoon/evening/night bank with CodePen shine-sweep animation on the chat empty state (single line, name only on the opener, segment-frozen).
- **Smart chip advice** - marketing names incl. SDM845-era + SM8150-class chips, per-chip quant/size recommendations with plain-language WHY, vendor logos (Snapdragon/Tensor/MediaTek/Kirin/Exynos/AMD/Intel incl. Windows CPU-vendor detection) with CPU-icon fallback.
- **RAM before→after tracking** - snapshot around every load, auto-refresh on load/unload, honest "Reading device memory" placeholder, dashboard self-heal when services register late.
- **System Logs upgrades** - context-guard refusal inputs, per-generation outcome line (tokens/total/first-token/result), prefill-timeout warn, gate-wait note, previous-run death importance + status, in-app native tombstone reporter (signal/PCs/modules/log tail), JVM stack capture, send-tap breadcrumb.
- **Windows local inference** - llama-server sidecar (CPU/Vulkan assets, progress, stale prune), honest no-engine states, imported-model Load fix.
- **Local inference tuning** - GGUF accel override (Auto/CPU/Force GPU), per-model benchmark + best badge, large-model mode, semantic recall strictness, core-aware threads, fit-aware GPU offload, flash-attention off on weak devices, batch threads by free RAM, pre-generate RAM gate, tightened low-RAM envelope.
- **Chat/composer batch** - TTS cleaner, inline composer-buttons section, tools horizontal scroll, suggestion-chip lifecycle, recall strictness control, arena pace, slide-deck/model-switcher/agent-IDE/browser splits.

### Fixed
- **On-device SIGSEGV during generation** - overlapping native decodes serialized (Dart gate, stop-join before ack, clearContext-under-decode guard, finish-awaits-stop, prefill abort flag, no background jobs on ERROR replies).
- **"Context is full" false refusal** - guard read stale n_past while the engine resets per call; now counts post-reset usage (LiteRT/server still accumulate).
- **Prefill timeout killing healthy slow prefills** - timeout now scales on the FULL prompt (system prompt included), 90s floor, 300s hard cap.
- **Send-time native crashes** - decode batch no longer hardcoded 512 (RAM-scaled), KV-shift window clamped, turn-2 prefill death envelope.
- **Onboarding overflow** with the name field; greeting segment mixing across rebuilds; brand assets missing from the bundle (explicit pubspec entry).
- **i18n parity** (pers_* + nav_hub + onboarding name keys across all 15 locales), composer toggle Obx reads, slide-maker overflows.

### Changed
- **Explore restructure** - `downloaded` filter removed from Local (downloaded models live in the Dashboard frame); scope toggle gains Dashboard (default); imports land back on Dashboard.
- **Org migration** to github.com/CubicLM/CubicLM (API, catalog, toolchains, docs, About); Personalize themes split; theme-token migration.

## [1.16.0+25] - 2026-09-17

### Added
- **Agentic execution engine (Toolkit → Agent Workspace)** — prompt → plan → tools → observe loop (cloud multi-provider + on-device), 14 built-in tools (files, shell, git, web, todo) with risk-aware approval gate (Deny / Always / Once), MCP merge, live execution trace, per-file undo/accept, checkpoint rollback.
- **Checkpoint / diff / undo system** — SHA-256 snapshots, pure-Dart LCS diff engine with viewer, disk-backed undo/accept per file, live file-watcher panel.
- **Sandboxed terminal rewrite** — per-project sessions (persisted transcript/history/CWD), quick-command chips, inline cwd-aware `$ ~/…` prompt, helper keys (ESC/TAB/CTRL-C/history/cursor/shell chars), destructive-confirm dialog, ANSI sanitization, 200KB live cap, transcript export, dev-server preview chip (output + `python -m http.server` sniffing), stdin-to-running-process, CWD marker protocol, apt non-interactive + live `[Y/n]` auto-confirm, SIGINT→SIGTERM→SIGKILL escalation.
- **On-device Ubuntu runtime + toolchains (Toolkit → Runtime & Toolchains)** — 3-step setup wizard + manager: Core Ubuntu 20.04 ARM64 rootfs + PRoot isolation (auto-switch from host shell), opt-in Node/Python/Android/C++/PHP stacks, Range-resume downloads, SHA-256 verify (embedded + sidecar + stale-cache auto-redownload), traversal-guarded extract, foreground-service keep-alive with progress. Runtime bundles ship separately (`runtime-2026.09` release: Core + Node, device-verified).
- **Setup recommendations (Mobile-Harness parity, skippable)** — onboarding page 4 + Settings → Recommended setup: task notifications, battery reliability (native keep-alive settings), agent runtime, cloud key, on-device model. Live status chips, nothing forced.
- **MH Settings parity on Config page** — Developer tools section (per-stack Add / % / Installed + progress) and Linux runtime section (arch/env/agent rows, clear-terminal-history with label flip, reliability help + Open Developer options).
- **Chat upgrades** — multi-chat switcher per project (auto-titled, persisted), attachments (25MB cap, workspace copy, LLM context), "Run in Terminal" from shell code blocks (confirm dialog), copy/share/raw views.
- **System Logs power tools** — full untruncated widget paths (private names included), screen environment block, trimmed stacks, user-action + route trails (bottom sheets/dialogs tracked), Agent/Runtime/Terminal/Update lanes with instrumentation, per-row Copy-diagnosis + Fix-with-Agent (prefills the agent), renderflex-overflow pattern.
- **CubicApp Builder** — AI project templates, live preview, ZIP export, on-device APK install (PackageInstaller + MIUI fallback, no ADB).
- **Live elapsed timer** on agent runs (`Working… 1:23`).
- **Preview loopback guard** — embedded WebViews stay on localhost/data/about, externals route out.

### Fixed
- **Slide Maker overflows** — count stepper squeeze (4.3px), style pill subpixel squeeze (0.56px), tall-layout canvas scale-down, comparison column flex errors; 330px regression test.
- **GetX empty-scope lint rows** — datasheet builds, bookmark early-return on blank tabs, RAM-fit dot subscription (now live-updating).
- **Runtime contracts** — core extracts to root (`ubuntu/` + `bin/proot`), guest `resolv.conf`, proot exec bit, `PROOT_LOADER(_32)` + `LD_LIBRARY_PATH` env, loader readiness gate, symlink-aware traversal guard (Ubuntu `..`/absolute links pass, escapes blocked).
- **Kotlin build** — `noBackupFilesDir` synthetic-property calls.
- **CI analyze gate** — `return await` inside try blocks (newer-SDK lint).
- **APK diet** — Vulkan validation `.so` (~14.5MB) excluded from packaging.

### Changed
- **Windows honesty pass** — Runtime installs disabled with explanation (native shell stated), notifications row Android/Web-only, APK-install button Android-only; `flutter build windows --debug` verified + smoke-run alive (Release link needs Firebase C++ SDK with Release libs — documented workaround in BUILD_AND_RUN.md).
- **Terminal transcript format** — output lines indent under commands; `Process exited with code N` on empty failures.
- **In-app updater** — SHA-256 verify of downloaded APKs against release `checksums.sha256` (fail-closed delete on mismatch).

## [1.15.1+24] - 2026-09-11

### Fixed
- **Release-build GGUF load crash (SIGABRT)** — R8 keep rules for the llama plugin and `kotlin.jvm.functions.Function1.invoke`: release-only minification renamed the JNI progress callback (`NoSuchMethodError LK3/t;.invoke`), killing the app with no log. Debug builds never minify, which is why it never reproduced locally. Verified via `mapping.txt`.
- **CI analyze gate** — scoped ignore for `cacheExtent` (renamed in newer SDKs; local toolchain stays 3.38.7).

## [1.15.0+23] - 2026-09-11

### Added
- **CubicDataSheet workspace (Toolkit)** — personal sheets + docs space: spreadsheet editor (formulas, 4-level cell locks with header unlock mode, per-cell copy, styles, checkboxes, notes/history, sheets tabs), document editor (8 block types, slash menu, outline, Markdown export), hybrid canvas (7 component types, prompt binding), file manager (folders, trash, dashboard, command palette + global search).
- **Uninstall-safe vault** — one JSON vault file in public storage (MediaStore on Android, Documents on desktop) so data survives app uninstall; 2s debounced autosave.
- **System folder picker for exports** — Settings → Export folder opens the Android file manager (browse/create/select any folder, persistable permission); exports save there directly with a Share action.
- **Local anti-repetition tuning** — presence/frequency penalties plus a wider penalty window for on-device generations.
- **Sticky RAM status bar** — pinned Local-tab header with live refresh and an info dialog explaining every row.

### Fixed
- **Follow-up repetition bug** — the native KV session now resets every turn so small models no longer regurgitate their previous reply; multi-turn input is exactly what was sent.
- **Crash-report version stamp** — previous-session death reports show the real build instead of "app unknown".
- **Transient-zero RAM guard** — native probe hiccups can no longer zero out RAM state (and poison the load gate).

### Changed
- **Low-RAM GGUF profile** — adaptive load reserve (256MB–1GB by file size), single-thread loads and image-cache clearing below 1.5–2GB free; flushed load-profile evidence for post-mortem logs.
- **Prompt templates** live under the composer + button sheet.

## [1.14.1+22] - 2026-09-10

### Fixed
- **Tiny models on ~1GB free RAM** — load reserve now scales with file size (256MB–1GB) instead of a fixed 1GB, so a 229MB model is attempted at 1.1GB free; single-threaded loads, image-cache clearing and a 512 ctx floor below 1.5GB.
- **Crash-report version stamp** — the previous-session death report now waits for version capture, so it shows the real build instead of "app unknown".
- **Load-profile evidence** — eviction/thread/context decisions flush to disk before the native call for post-mortem diagnosis.

### Added
- **Sticky RAM status bar** — pinned above the Local model list (no longer scrolls away), with an info button explaining every row in plain language.

## [1.14.0+21] - 2026-09-10

### Added
- **Standalone Toolkit page** — Battle Arena and Slide Maker moved out of Model Hub into their own bottom-navigation destination (15-language label).
- **Combined build-setup switcher** — Framework, Component Library and Design System as tabs in one sheet; the composer shows a single summary chip.

### Fixed
- **Low-RAM GGUF loads** — pool eviction below 3GB free, thread clamps, one reduced-footprint retry and a 512 ctx floor, so small models load on 4GB phones instead of killing the app.
- **Model Hub GetX warning** — removed the empty outer observer left over from the Toolkit move.

### Changed
- **Runtime adapters split per framework** — static, Vite (incl. Vue 3), Next.js and generic Node validation plus dev-server args each live in their own file; shared source-hygiene checks stay common on purpose.

## [1.13.0+20] - 2026-09-10

### Added
- **Streaming upgrades** — granular thought/answer streaming state, prompt template management, multi-select messages, live context-window progress bars for local and cloud modes.
- **Asset browser + vision stabilization** — in-app asset browser, hardened vision controller for image input.
- **Project management, artifacts & RAG** — project CRUD, artifact versions, enhanced retrieval support in chat.
- **Builder configuration** — agent builder setup and project initialization flow.

### Fixed
- **GGUF load validation** — full tensor-table validation plus correct 24-byte header offset catch truncated/corrupt files before native mmap; certain-only quant table.
- **Chat crash guards** — artifact panel null-guard, sidebar Rx init no longer fires setState during build.
- **Preview layout** — AgentPreview resize-handle overflow and nested-Expanded parent-data crash fixed.
- **Vision error UX** — sending an image to a non-vision model now explains the problem instead of dumping a raw 404.
- **Build pins** — Gradle JVM pinned to C:/JDK17 (Temurin 17); `dynamic_color` pinned to 1.8.1.

### Changed
- Agent IDE toolbar reorganized with artifact safety; manual radio lists replaced by RadioGroup component.

## [1.12.0+19] - 2026-09-09

### Added
- **Intelligent code editing** — ghost-text autocompletion, AI inline-edit dialog for selected code, visual DiffView for pending changes, @mentions for files/symbols, floating prompt overlays on preview elements.
- **Studio-grade preview** — browser-style header, resizable viewport, JS bridge for element hover/selection, VersionTimeline build history, auto-scroll during streaming, Dart/Python/TSX syntax highlighting.
- **Agent upgrades** — automated npm install, console log buffering, binary file writes, brand-identity + architecture prompt tags, new KnowledgeGraph/ResponsiveGrid/ComponentCard views.

### Fixed
- **Silent model-load death** — llama foreground service declared in manifest (was missing: fatal on Android 14+); native `Error`s now reach Dart instead of killing silently; kill-proof breadcrumb reports the death step on next launch; Load buttons guarded end-to-end.
- **Engine separation** — GGUF and LiteRT now run in isolated engines with zero shared state; GGUF edits can no longer break LiteRT and error traces name the engine.

## [1.11.0+18] - 2026-09-09

### Added
- **Direct device export** — every export (chat, slides, logs, backup, zip) now saves via the system Save dialog instead of the share sheet; works with no receiver apps installed.
- **CubicWeb visual edit** — long-press any preview element to add it as AI context; preview screenshot capture as vision input; project fork.
- **Live build timeline** — chat shows thinking → files → errors → fixes live, plus rich completion summaries listing changed files.
- **Framework guard** — Node frameworks with no runtime offer a static-HTML build up front instead of an unpreviewable project; Export ZIP replaces the dead cloud button when unconfigured.

### Fixed
- **Local inference KV overflow** — native session is cleared before overflow, oversized prompts trim history, repeated decode failures trigger a full native reload + retry with an honest message.
- **Truncated source** — capped files now surface as blocking preview issues instead of silently serving partial code.
- **Vite/Next.js pipeline verified** — lossless parse/write proven by round-trip tests; no Node on Android documented with static fallback.

### Changed
- **Codebase modularized** — giant views split into focused files (chat 3555→551, model 3754→869, settings 2690→505 lines); backup logic extracted to a pure service.

## [1.10.1+17] - 2026-09-08

### Fixed
- **Model Load instant-close** — corrupt/truncated GGUF files aborted the native loader with no catch possible; Dart now validates the GGUF header (magic/version/tensors/size) before the FFI boundary and shows a re-download prompt instead of dying.
- **RAM hard-block** — loading when free RAM < file + KV cache + 1GB headroom silently crashed; now blocked outright with the exact shortfall. Pre-native evidence log added so any future abort is debuggable.
- **Log .txt export on MIUI** — share-sheet failure fell into "Export failed"; now falls back to app-files copy + clipboard with the saved path.

## [1.10.0+16] - 2026-09-08

### Added
- **New cloud providers** — AgentRouter (non-profit OpenAI gateway), OrcaRouter (cost-price gateway, `sk-orca-` keys, `vendor/model` IDs + `orcarouter/auto`), APInex (one-key gateway across 7 vendors). 23 providers total.
- **Verify-before-save keys** — key dialog checks the live endpoint first (nothing saved), shows *Verified — N models found*, then unlocks Save; editing invalidates; clear (X) + paste moved above the field.
- **Honest model probes** — connection-fast testing (first chunk = online, 15s window), one retry for transient 429/5xx, 250ms stagger, fail-closed key lookup.
- **Slide Maker chart layout** — bar/donut/line charts (Flutter CustomPainter in-app, CSS/SVG in HTML, visual bars in PPTX); AI refine per slide, one-click restyle, audience targeting, thumbnail strip, duplicate slide, 20-slide max.
- **CubicWeb Builder IDE split** — wide screens show chat (left) + live preview/files (right) side by side with pane headers; narrow keeps tabs.

### Fixed
- **Ghost-key bug** — unlisted provider IDs borrowed the OpenAI key and showed as configured; unknown IDs now fail closed in UI + send path.
- **Provider ordering** — Custom always top, keyed (pinned → time/name) above, keyless in a separate Add-Key section, switcher shows keyed only; removed dead auto-detected vendor cards.
- **Zero-quota + wrong-key messages** — quota-0 and non-`AIza` Gemini keys now explain themselves.
- **Slide HTML export** — comparison/timeline lists render; free-layout notes included; touch/swipe navigation on mobile.
- **Image save on Windows** — gallery plugin is Android/iOS only; desktop now saves via native file dialog.
- **Edit dialog data loss** — comparison columns + chart data preserved and editable.

## [1.9.0+15] - 2026-09-07

### Added
- **CubicWeb Builder full flow** - plan mode, checkpoint/undo history, syntax-highlighted editor, diff view, responsive viewports, screenshot-to-code, keyboard shortcuts, 6 project templates, split pane (landscape), deploy to Vercel/Netlify, share link, GitHub export, component library, extended-thinking + web-search toggles, browser auto-test with auto-fix.
- **Live streaming build** - files appear in the Files tab as the AI writes (writing badges, live highlighted editor, auto-open); static preview reloads live v0-style with progress pill; cancel rolls back to checkpoint.
- **Real local runtime layer** - project detector (static/Vite/Next/Node), source validator, dev-server manager (npm install, free-port pick, URL parse, health check, crash watcher, restart), real shell terminal with history/autocomplete/stdin attach.
- **Terminal CLI manager** - install catalog (Claude Code, OpenCode, Cline, Kilo — verified packages), one-tap npm installs, Open/Verify/Update/Repair/Uninstall, persistent registry, ANSI-safe log, storage + cache tools.
- **CubicWeb System Logs** - structured runtime/platform diagnostics (CW-* codes, evidence classifier, dedup, traces, redaction, persistence), diagnostics screen with filters/details/actions, AI no-rewrite guards.
- **Next.js pipeline** - atomic writes, byte-for-byte integrity gates, framework adapters, `npm run build` validation, load-failure forwarding, external-browser button.
- **Cloud model tools** - Import from /models (new-count report), Test all models (online/failed dots + latency), auto-hide failed, auto-sync interval (configurable 6h–weekly) with sync row.
- **Agent IDE chat tab + model switcher** - conversation transcript with the builder AI; model/provider switch from the AppBar.
- **Preview reload + live build status** - reload button + URL bar; preview shows live progress (streaming/files) until output is ready.
- **Browser-run prompt rules** - Vue/React require import maps + esm.sh (kills the bare-specifier TypeError); plain-JS rule bans silent TS failures.
- **Web TTS / downloads / notifications / Model Hub guard** - read-aloud in browsers, real file downloads, background-done ping, model-download guard with Cloud pointer.
- **Explore Toolkit tab** - Model Hub + Toolkit; Battle Arena, Slide Maker and CubicWeb Builder as widget cards.
- **Slide viewer modes + freehand layout + manual photos** - Docs/Slides/PDF switcher, drag/resize boxes, gallery/camera per slide.
- **F-Droid fastlane metadata** - store submission title/descriptions/changelog/icon.

### Fixed
- **Header cleanup** - project identity lives in the AppBar (name + framework/files, History + Auto-fix + New actions); duplicate below-header cards removed; composer options identical pre/post build.
- **Template grid overflow** - template picker scrolls on short screens.
- **RadioListTile / Focus onKey deprecations** - migrated to RadioGroup + onKeyEvent; const/lint pass clean.
- **Chat menu + SizeTransition** - menu always visible with graceful disables; SDK-spanning deprecation silence (CI green).
- **Static 404 wording** - neutral file-not-found; routing specifics live in the preview diagnosis card.

### Performance
- **Streaming throttles** - partial parse ~2/sec, live disk write 1.5s, preview reload only on change; capped buffers and file sizes throughout.

### Fixed
- **Runtime hardening** - npx version probe, live "which runtimes are running" registry (dev servers + CLI sessions), Case-A regression pins (framework kinds never route static), template grid scrolls on short screens.

## [1.8.1+14] - 2026-09-05

### Fixed
- **Chat ⋮ menu always visible** - was hidden entirely with no open chat, so Battle Arena (and everything else) was unreachable from the empty state; session items now disable gracefully instead.

## [1.8.0+13] - 2026-09-05

### Added
- **Battle Arena** - chat ⋮ menu → race up to 4 cloud models (same/different providers) on one prompt with live monitor (finish order, tok/s, length) and weighted overall verdict (40/30/30); One-by-one mode runs contenders serially in pick order and allows the loaded on-device model; v2 adds metric bars + TTFT, provider + FREE filters, full markdown responses with code preview, per-response TTS + .md export.
- **F-Droid flavor** - `fdroid` build flavor (`com.cubiclm.app.fdroid` suffix); Crashlytics inert without `google-services.json`.
- **Staged rollout** - backend-free buckets (10/25/50/100% over 7 days); manual checks bypass; rollout state on Update page.
- **Opt-in local stats** - device-only counters (messages/images/loads/cloud calls) with viewer + reset; off by default.
- **Web build fixed** - stub parity (shared SocFamily, engine + download stubs); `flutter build web` green.
- **Windows installer script** - Inno Setup `windows/installer/cubiclm.iss` (unsigned; signing documented).

### Fixed
- **versionCode downgrade trap** - v1.6.0 shipped code 2011 vs small pubspec numbers, which Android rejects as a downgrade; `build.gradle.kts` now adds a +100000 base (verified 100012+) and the release checklist mandates aapt verification.

## [1.7.0+12] - 2026-09-05

### Added
- **Windows toast notifications** - background-done ping via WinRT (`win_toast` facade + web stub).
- **Desktop pause-draft** - window blur snapshots streaming replies (kill-recovery parity with Android).
- **Parity verification doc** - `docs/TASK_VERIFICATION_ANDROID_TO_WIN.md` (APK + bundle teardown, checklist, corrections).
- **Update center** - App info → View Update status page (icon, status, version, highlights, check/install, ⋮ menu with Update Settings / What's New / More → Feedback & Privacy Policy).
- **Update settings** - auto-download master, Wi-Fi-only, mobile-data, scheduled hours with on/off time pickers, auto-install, auto-check; enforced via connectivity_plus + time window.
- **Device specification card** - Nodes → Config shows Device (brand+model), OS version, CPU cores/ABI, RAM with free-space bar, display size, plus one-tap refresh.

## [1.6.0+11] - 2026-09-05

### Added
- **Offline outbox** - network failures queue text/file prompts (FIFO, cap 20, per-chat); auto-send on next send/open with 2-min backoff.
- **Pause-draft kill recovery** - backgrounding mid-answer snapshots the partial reply; superseded drafts are dropped on completion/stop.
- **Launcher shortcut** - long-press app icon → New chat (Android static shortcut).
- **Undo delete chat** - 5s UNDO snackbar restores session + messages.
- **Whole-chat PDF export** - chat menu → Export as PDF (same Bangla-safe raster builder).
- **Local sampling controls** - Top-P / Top-K / repeat-penalty sliders (Nodes → Config); plumbed through GGUF + LiteRT (cloud keeps provider defaults).
- **Chat labels/folders** - free-form label per chat, drawer chips filter, menu dialog with existing-label shortcuts.
- **Per-chat lock** - device-auth gate on open (title stays visible); menu toggle.
- **Settings-only sync** - export/import preferences without secrets (API keys + custom profiles excluded by name + pattern).
- **Skill share** - preview dialog → Share .md (frontmatter bundle, re-importable via From file).
- **Server request viewer** - Nodes → Node shows last 10 requests (status/method/path/IP, 2s poll).
- **Share-target** - Android ACTION_SEND text lands in the composer (manifest + channel + warm/cold hooks).
- **Background-done ping** - answer finishing while backgrounded fires a notification with preview.
- **Cold-start trace** - `[boot +Nms]` phase lines (critical path, first frame, deferred done) in System Logs.
- **CI gate** - analyze + test on push/PR to main.
- **Quant variants schema** - catalog `variants[]` (quant/filename/url/size) parsed + card picker + filename-keyed download resolution (no data seeded yet).
- **History-budget unit tests** - pure trim logic extracted to `lib/utils/history_budget.dart` (9 tests).

## [1.5.0+10] - 2026-09-05

### Added
- **Chat context memory guard** - history rebuilt from storage with token-budget trim (local ~60% ctx, cloud 48k chars); oversized turns middle-truncated, current + previous turn always kept; UI fallback when storage is empty; per-send `Chat context: N turns…` proof line in System Logs.
- **Prompt templates** - 6 built-ins (explain/fix/summarize/ELI12/translate/mail) + custom add/delete, one-tap insert from the composer.
- **Multi-select messages** - long-press or header toggle → bulk copy/share/delete with a selection bar.
- **Per-chat model pin** - switcher-sheet toggle remembers the active local/cloud model for one chat (📌 pill), auto-applied on open.
- **Side-by-side compare** - one-shot challenger (cloud or downloaded local) answers the same prompt; primary setup restored in `finally`.
- **Cloud usage estimates** - per-provider in/out tokens + calls (chars/4) in Explore → Online, with reset.
- **MCP tool approval** - Deny / Allow once / Always-allow gate (fail-closed) + Explore toggle.
- **Auto backup** - silent JSON every N days (last 3 kept) in App Settings → DATA.
- **Lock options** - re-lock timeout (immediate/1/5/15 min) + biometric-only mode.
- **Hidden chats** - stronger hide than archive (out of drawer AND search) with show/hide toggle.
- **Local API hardening** - 120 POSTs/min/IP rate limit (429), in-memory request ring surfaced in capabilities, honest 400 for `/v1/embeddings`.
- **Claude-style prompt View/Code** - every AI answer gets a View ↔ raw toggle; Code mode copies/exports the exact visible text (.md + PDF via share sheet).
- **Chat header overflow menu** - Find / Export / Select moved into a ⋮ menu with icons (cleaner 360dp header).

### Fixed
- **HTML preview localStorage crash** - preview now loads with `https://localhost/` origin + DOM storage enabled (`SecurityError` gone for games with saves/high-scores).
- **Code-block header overflow** - 39px right overflow on narrow screens; buttons go icon-only under 320dp.
- **Provider 429 wall** - rate-limit errors now show a short remedy bubble (wait/retry ETA, BYOK hint); full JSON stays in System Logs.
- **Log spam** - 60 per-vendor `Auto-detected provider` rows collapsed to one summary line.
- **Assistant Copy included think tags** - copy/export now uses the visible answer text.

## [1.4.0+9] - 2026-09-04

### Added
- **Find in chat** - in-conversation search with match counter, prev/next jump, and deep search across older pages.
- **Per-chat persona** - extra instructions per conversation (empty = global prompt), editable from the chat menu.
- **Archive chats** - hide from history with a show/hide toggle; survives backup/restore.
- **Encrypted backups** - optional AES-256-CBC passphrase encryption plus optional image inclusion (was plaintext, imageless).
- **Multi-MCP servers** - connect several servers at once with per-server tokens, merged tools, and collision-safe routing.
- **Image controls** - negative prompt, guidance (CFG) slider, and fixed/random seed in Settings.
- **Hands-free voice mode** - listen → auto-send → speak reply → listen loop with headset toggle.
- **Tasks export ADB scripts** - planner output becomes a runnable `.sh` via share sheet (on-device shell exec is impossible for stock apps).
- **OTA model catalog** - `assets/catalog/models.json` fetched with validation, cache, and bundled fallback (`dart run tool/gen_catalog.dart` to regenerate).

### Changed
- **Updater picks the right APK** - ABI-matched split asset instead of first `.apk`; install-permission gate with settings deep-link.
- **Local server secure by default** - auto-generated API key enforced on first start (LAN bind kept).
- **Mic + STT** - runtime microphone permission flow; recognition follows the app language (was hardcoded `en_US`).
- **Streaming performance** - memoized markdown stylesheets/builders, chat pagination (100/page with load-more), sidebar search on isolate, image preload, PDF/DOCX/PNG/base64 on workers.
- **History hygiene** - 500-session cap (unpinned eviction), paused-download TTL, crash-orphan `.part` sweep, gallery existence cache.
- **MCP settings** - card is now a multi-server summary linking to Explore manager.
- **Deps** - removed dead `flutter_inappwebview` (+ orphan WebGPU asset), `speech_to_text` 7.4 migration.
- **Windows build** - vendored `speech_to_text_windows` fix (upstream registration bug).
- **Desktop parity** - App Lock screenshot blackout (`FLAG_SECURE`), real Windows RAM detection, close guard, shortcuts, save dialogs.

### Fixed
- **Backup restore always invalid** (bytes stringified), **pin-sort jump**, **Windows image-attach crash**, **lock race/enrollment**, **mic dead button**.
- **New-chat/revision/branch/export flows** made pagination-safe (context from storage, full-history branch, window-edge guards).

## [1.3.0+8] - 2026-09-03

### Added
- **Biometric App Lock** - `local_auth` gate (Android biometrics + Windows Hello) on launch and background-resume, with lock screen, enrollment detection, and device-PIN fallback.
- **Chat backup & restore** - export every session/message to JSON (Android share sheet, Windows save dialog), validated merge-import, plus **session pinning** (pinned chats float to top).
- **In-app APK update** - GitHub Releases check with download progress and one-tap install on Android; Windows links out to the desktop build.
- **Save models to Downloads** - Model Hub can save GGUF/LiteRT files to the system Downloads folder (Android DownloadManager bridge, desktop stream-then-move with auto-rename).
- **Desktop shortcuts & close guard** - `Ctrl+N` new chat, `Ctrl+F` history search, `Ctrl+,` settings, `Ctrl+1..4` tabs; window close confirms while generating/downloading.
- **Read-aloud (TTS)** - per-bubble text-to-speech with App Settings toggle, locale-matched voices.
- **Gallery history** - SD1.5 generations persist (capped at 200, oldest evicted with files).
- **3-page onboarding** - private/cloud/model setup flow with recommended-model deep link to Explore.
- **Full i18n** - 243 keys x 15 languages, 100% coverage with instant switch.
- **Log viewer + notification history + web-fetch source pills** - in-app diagnostics, past notifications, URL-augmented answers with Sources chips.

### Changed
- **Streaming performance** - chat list no longer rebuilds per token (scoped `Obx` + `RepaintBoundary`), token flush `40ms` to `150ms`, `cacheWidth` thumbnails, one-time base64 decode in composer.
- **Boot recovery** - `BootReceiver` no longer launches the UI (blocked since Android 10); resumes interrupted model downloads via the foreground service only.
- **Windows device info** - real RAM via `device_info_plus` (was fake 4 GB mistuning context sizes); processor label.
- **Manifest hardening** - backup rules wired (`dataExtractionRules`), predictive back, per-app language config (15 locales).
- **Deps** - removed dead `firebase_messaging`, `speech_to_text` 7.4.0.

### Fixed
- **Backup restore always reporting invalid** - picked bytes were stringified (`"[123, ...]"`) instead of UTF-8 decoded.
- **Windows image-attach crash** - gallery pick routes through FilePicker (no `image_picker_windows` registered); camera shows guidance instead of `MissingPluginException`.
- **App Lock first-launch race** - gate awaits biometric detection instead of fail-opening; nothing-enrolled honesty in settings.
- **Mic dead button** - hidden when STT unavailable, snackbar on failed start.
- **Windows build (STT plugin)** - vendored `speech_to_text_windows` 1.0.1 under `local_plugins/` fixing upstream `pluginClass` + missing public header (fatal C1083/C3861).
- **Stale channel name** - `com.aichat.ai_chat/model_import` renamed to `com.cubiclm.app/model_import` on all 4 ends.
- **New chats jumping above pinned sessions** until reload.

## [1.2.0+7] - 2026-08-28

### Added
- **Multi-language support** — 15 languages (EN, BN, HI, AR, ZH, ES, FR, JA, KO, PT, DE, TR, ID, RU, UR) with instant-switch Apple-style picker in App Settings. GetX translations, ~70 keys × 15 languages.
- **GitHub community infrastructure** — issue forms (15 types), PR template, CONTRIBUTING, CODE_OF_CONDUCT, SECURITY, SUPPORT, auto-label workflows, Dependabot, FUNDING.yml, 51 synced labels.

### Fixed
- **Android build stability** — Gradle JVM heap reduced from 8 GB to 3 GB (`-Xmx3072m`) to prevent Kotlin daemon incremental cache OOM/corruption on 16 GB machines. Stale caches cleaned.

## [1.1.0+6] - 2026-08-28

### Added
- **Windows Desktop (production)** — Signed `cubiclm.exe` bundle (`41.1 MB` / `16.22 MB` zip) ships alongside Android APK. Same `lib/` codebase, no separate fork.

### Fixed
- **Windows build** — `CMAKE_POLICY_VERSION_MINIMUM 3.5` for Firebase C++ SDK (CMake 3.5 compat removed in 4.x), `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS` for `flutter_inappwebview_windows` / MSVC 14.51 STL1011, `native_assets` install guard (`if(EXISTS)`), and missing ATL headers (`Microsoft.VisualStudio.Component.VC.ATL`).

### Known Limitations
- **Web** — `dart:ffi` (`sd_ffi_bindings.dart`) not yet web-compatible; `flutter build web` fails. Tracked for next release. Android + Windows are the supported targets for `v1.1.0`.

## [1.0.5+5] - 2026-08-28

### Added
- **Windows Desktop** — Flutter Windows shell via `flutter create --platforms=windows` + `window_manager` (`400×700` min, `1280×800` default, centered, `CubicLM` title). Single codebase (`lib/`) ships to Android, Web, and Windows.
- **Shared platform links** — `shared/constants/platformLinks.dart` + `lib/shared/constants/platformLinks.dart` (re-export) with `REPLACE_ME_*` placeholders; all `About` screens import from here (§5.4.1).
- **Cross-platform About** — per §5.5.2: Web links to Desktop+Android+changelog, Desktop links to Website+Android+changelog, Android links to Website+Desktop+changelog; never to itself. Shows `platformLabel • version` from `PlatformLinks` + `SettingsController.appVersion` (§5.5.5).
- **Startup auto-load** — `App Settings → STARTUP → Auto-load last model` (`keyAutoLoadLastModel`), deferred until chat UI idle (splash gone + `DeviceInfo` ready + `1200ms`), with `90s` crash-loop guard, `80%` RAM guard, `90s` load timeout, and resident-model check.

### Changed
- **Warm native splash** — `android/res/values/colors.xml` + `drawable*/launch_background.xml` now `#F8F4ED` (`Dt.canvas`) instead of white — seamless native→Flutter transition.
- **Smooth splash exit** — `splash_view.dart` `RepaintBoundary` isolation + `760ms` fade-in/out, `1380ms` dwell before `Get.offAllNamed(home)`; deferred heavy services now `2200ms` after `runApp()` (was `900ms`), never janks shimmer.
- **Header & composer sync** — both `Obx` on `InferenceService.loadedModelName` / `LocalImageService.loadedModelName`; composer pill `Flexible` + `14` char truncate fixes `RenderFlex overflow 4.4/12px` on 360dp.
- **Download resume** — `download_service.dart` stale `paused_downloads.json` cleanup via `isModelDownloaded` + `ModelController.refreshDownloaded()` fixes “completed but still shows downloading”.
- **Log copy toast** — `log_view.dart` `Get.snackbar BOTTOM` → `AppSnackbar.showTop` (spring, `copyCheck`).

### Fixed
- `HiveService` per-box `3s` timeout + `_MemoryBox` fallback (was `Future.wait` on 7 boxes, one corrupt killed all).
- `ChatController` → `HiveService` defensive `isOpen` + `on HiveError` (was `Box has already been closed` flood).
- `InferenceService` growable `residentTextModels` (was `FixedLengthListMixin` on `clear()`).
- `SkillRegistryService` missing `try` brace.

## [1.0.4] - 2026-08-21

### Added
- Skills + MCP 4-way toggle in Explore, GitHub/URL skill import, MCP remote HTTP/SSE, notification history, web source favicon chips, ThinkingOrbs per-context picker.

### Fixed
- Model switcher free filter, serial numbers, header model row non-tappable, sticky Explore toggle.

## [1.0.0] - 2026-08-01

- Initial Android release — local llama.cpp/LiteRT-LM + cloud providers + OpenAI-compatible server.

