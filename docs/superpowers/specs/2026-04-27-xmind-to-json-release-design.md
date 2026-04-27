# xmind_to_json Release-Ready Gem Design

## Purpose

Prepare this repository for a public RubyGems-ready `xmind_to_json` v0.1.0 release without pushing to RubyGems. The release should provide a clean Ruby API, Rails-friendly usage, CLI tools, reliable XMind package detection, complete automated tests, CI coverage, and a local release commit/tag.

## Naming and Compatibility

- Gem name: `xmind_to_json`.
- Primary require path: `require "xmind_to_json"`.
- Public constant: `XmindToJson`.
- Do not keep the old `Xmind2Json` compatibility constant or require path.
- Version: `0.1.0`.
- Minimum supported Ruby: `>= 2.5`.

This is intentionally a breaking rename before public release, so the published API starts clean and Ruby-conventional.

## Public API

Primary API methods:

```ruby
XmindToJson.parse(source, pretty: false)          # => JSON String
XmindToJson.parse_file(path, pretty: false)      # => JSON String
XmindToJson.parse_io(io, pretty: false)          # => JSON String
XmindToJson.parse_upload(upload, pretty: false)  # => JSON String
XmindToJson.parse_hash(source)                   # => Array<Hash>
XmindToJson.detect_version(source)               # => :zen or :legacy
```

`parse` and its semantic wrappers return compact JSON by default. Passing `pretty: true` returns pretty-printed JSON. `parse_hash` returns the normalized Ruby structure for Rails JSONB storage or application-level processing.

## Package Reading and Format Detection

`.xmind` files are ZIP containers. The gem reads existing `.xmind` containers; it does not create, compress, or write `.xmind` files.

Introduce a focused package-reading layer, such as `XmindToJson::PackageReader`, responsible for:

- Accepting path strings, `Pathname`, `IO`, `StringIO`, and Rails-style upload objects.
- Opening ZIP data in memory without extracting entries to disk.
- Locating the primary content entry by this priority:
  1. Root `content.json`
  2. Nested `content.json`
  3. Root `content.xml`
  4. Nested `content.xml`
- Choosing JSON when both JSON and XML entries exist.
- Ignoring non-primary entries for v0.1.0, including `manifest.json`, `metadata.json`, `resources/`, and `Thumbnails/`, while allowing future metadata expansion.
- Raising a specific encrypted-file error when a password-protected or unreadable encrypted entry is detected.

Modern XMind files generally store primary content in `content.json`; legacy XMind 6/7/8 files use `content.xml`. Some generators include both, where XML may only exist for old-client compatibility, so JSON must win.

## Parsers and Output Structure

Keep parsers isolated from filesystem and ZIP concerns:

- `XmindToJson::ZenParser` parses modern JSON content.
- `XmindToJson::LegacyParser` parses legacy XML content.

Both parsers normalize to `Array<Hash>`. The normalized structure should stabilize core fields while preserving unknown JSON fields where practical. Standard fields include:

- `id`
- `title`
- `rootTopic`
- `children`
- `notes`
- `labels`
- `markers`
- `relationships`
- `boundaries`
- `summaries`
- `image`
- `position`

The gem should not attempt to fully preserve every private XMind styling detail in v0.1.0. It should preserve useful known fields and avoid discarding future JSON fields unnecessarily.

## Errors

Use exception-based error handling:

- `XmindToJson::Error`
- `XmindToJson::FileNotFoundError`
- `XmindToJson::InvalidFormatError`
- `XmindToJson::EncryptedFileError < InvalidFormatError`
- `XmindToJson::ParseError`

Rails applications can rescue these exceptions directly. Invalid source objects should raise `ArgumentError`.

## CLI

Publish two executable commands:

- `xmind_to_json` as the primary command.
- `xmind2json` as a short alias.

CLI behavior:

- Default output is pretty JSON.
- `--compact` prints compact JSON.
- `--version` prints the gem version.
- `--help` prints usage.
- Errors are written to stderr and return a non-zero exit code.

Examples:

```bash
xmind_to_json mindmap.xmind
xmind_to_json mindmap.xmind --compact
xmind2json mindmap.xmind > mindmap.json
```

## Project Structure

Target structure:

```text
lib/
  xmind_to_json.rb
  xmind_to_json/
    version.rb
    errors.rb
    package_reader.rb
    zen_parser.rb
    legacy_parser.rb

exe/
  xmind_to_json
  xmind2json

spec/
  xmind_to_json_spec.rb
  package_reader_spec.rb
  zen_parser_spec.rb
  legacy_parser_spec.rb
  support/
    fixture_helper.rb

.github/
  workflows/
    ci.yml
```

Rename `Xmind2Json.gemspec` to `xmind_to_json.gemspec`, set `spec.name` to `xmind_to_json`, set `spec.bindir` to `exe`, and include both executables.

The gemspec must package the renamed library files reliably. Because `git ls-files` excludes untracked files, release validation must include local gem install and require smoke tests.

## Tests

Use RSpec as the test framework. Required coverage:

- Package reader:
  - Root and nested `content.json`.
  - Root and nested `content.xml`.
  - JSON and XML both present, with JSON priority.
  - `manifest.json`, `metadata.json`, `resources/`, and `Thumbnails/` present but ignored as primary content.
  - Non-ZIP input.
  - ZIP without primary content.
  - Path, `Pathname`, `IO`, `StringIO`, and upload-like objects.
- API:
  - `parse` returns JSON string.
  - `parse(pretty: true)` returns pretty JSON.
  - `parse_hash` returns `Array<Hash>`.
  - Semantic wrappers call the same pipeline.
- Parsers:
  - Modern JSON core fields, relationships, summaries, boundaries, images, notes, labels, markers, children, and unknown fields.
  - Legacy XML core fields, attached/detached children, notes, labels, markers, relationships, boundaries, summaries, images, and positions.
- CLI:
  - Pretty default output.
  - `--compact` output.
  - `--version` and `--help`.
  - Error exit codes.

## CI

Add GitHub Actions for Ruby:

- `2.5`
- `2.7`
- `3.0`
- `3.2`
- `3.3`

CI should run:

```bash
bundle install
bundle exec rake
gem build xmind_to_json.gemspec
```

Implementation must avoid Ruby features newer than 2.5, including `filter_map`, pattern matching, endless ranges, and newer keyword-argument assumptions.

## Release Flow

Do not push to RubyGems in this task.

Release-ready completion means:

1. Tests pass locally.
2. CI workflow exists.
3. `gem build xmind_to_json.gemspec` succeeds.
4. Local gem install succeeds.
5. Installed require smoke test succeeds:
   ```bash
   ruby -rxmind_to_json -e 'puts XmindToJson::VERSION'
   ```
6. API and CLI smoke tests pass against generated `.xmind` fixtures.
7. Release commit is created.
8. Local tag `v0.1.0` is created.

Do not commit generated `.gem` packages or private real-world XMind samples.

## Out of Scope

- Pushing to RubyGems.
- Creating or writing `.xmind` files.
- Supporting `.opml`, `.md`, `.mm`, PDF, PNG, or other non-`.xmind` formats.
- Guaranteeing full fidelity for every XMind private styling field.
- Committing real user `.xmind` samples.

## Risks and Mitigations

- Ruby 2.5 compatibility can conflict with modern dependency releases. Mitigate by bounding runtime and development dependencies and validating in CI.
- Packaging can miss files when they are untracked. Mitigate with local install/require smoke tests.
- XMind may add new metadata files or fields. Mitigate by keeping content discovery in `PackageReader` and preserving unknown JSON fields where practical.
- Encrypted XMind behavior may depend on rubyzip. Mitigate with explicit tests for unreadable entries and a dedicated `EncryptedFileError`.
