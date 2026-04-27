# xmind_to_json Release Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Convert the current Xmind2Json repository into a RubyGems-ready `xmind_to_json` v0.1.0 gem with a clean `XmindToJson` API, robust `.xmind` ZIP package detection, CLI tools, tests, CI, and local release tag.

**Architecture:** Keep ZIP/package reading separate from content parsing. `XmindToJson` exposes the public API and JSON serialization, `PackageReader` locates and reads `content.json` or `content.xml`, and focused parsers normalize modern JSON and legacy XML into `Array<Hash>`.

**Tech Stack:** Ruby >= 2.5, rubyzip, rexml, JSON stdlib, OptionParser stdlib, RSpec, Rake, GitHub Actions.

---

## File Structure

Create or modify these files:

- Create: `lib/xmind_to_json.rb` — public API entry point and JSON serialization.
- Create: `lib/xmind_to_json/version.rb` — `XmindToJson::VERSION = "0.1.0"`.
- Create: `lib/xmind_to_json/errors.rb` — public exception classes.
- Create: `lib/xmind_to_json/package_reader.rb` — ZIP container reading, content discovery, and format detection.
- Create: `lib/xmind_to_json/zen_parser.rb` — modern `content.json` parser.
- Create: `lib/xmind_to_json/legacy_parser.rb` — legacy `content.xml` parser.
- Create: `lib/xmind_to_json/cli.rb` — shared CLI implementation for both executable names.
- Create: `exe/xmind_to_json` — primary executable.
- Create: `exe/xmind2json` — short alias executable.
- Create: `xmind_to_json.gemspec` — canonical gemspec.
- Modify: `Gemfile` — point Bundler at `xmind_to_json.gemspec`.
- Modify: `Rakefile` — keep RSpec default task and gem tasks.
- Modify: `README.md` — public English usage, Rails examples, CLI, release notes.
- Modify: `README_CN.md` — Chinese usage matching the public API.
- Create or modify: `.gitignore` — exclude built gems and private sample files.
- Create: `.github/workflows/ci.yml` — Ruby matrix CI.
- Rename or replace specs under `spec/` to target `XmindToJson` and new paths.
- Remove old release-facing files after migration: `Xmind2Json.gemspec`, `lib/Xmind2Json.rb`, `lib/Xmind2Json/`, and `bin/xmind2json.rb` if superseded by `exe/`.

Implementation must not preserve `Xmind2Json` as a public compatibility alias.

---

### Task 1: Baseline Packaging Guard and Rename Skeleton

**Files:**
- Create: `lib/xmind_to_json/version.rb`
- Create: `lib/xmind_to_json/errors.rb`
- Create: `lib/xmind_to_json.rb`
- Create: `xmind_to_json.gemspec`
- Modify: `Gemfile`
- Modify: `.gitignore`
- Remove after replacement: `Xmind2Json.gemspec`
- Test: `spec/xmind_to_json_spec.rb`

- [ ] **Step 1: Write the public API skeleton test**

Create `spec/xmind_to_json_spec.rb` with this content:

```ruby
# frozen_string_literal: true

require 'spec_helper'
require 'json'

RSpec.describe XmindToJson do
  describe '.parse' do
    it 'returns compact JSON by default' do
      path = create_zen_xmind(File.join(tmpdir, 'simple.xmind'), zen_simple_sheets)

      json = described_class.parse(path)

      expect(json).to be_a(String)
      expect(json).not_to include("\n")
      expect(JSON.parse(json).first['title']).to eq('Sheet 1')
    end

    it 'returns pretty JSON when requested' do
      path = create_zen_xmind(File.join(tmpdir, 'pretty.xmind'), zen_simple_sheets)

      json = described_class.parse(path, pretty: true)

      expect(json).to include("\n")
      expect(JSON.parse(json).first['rootTopic']['title']).to eq('Central Topic')
    end
  end

  describe '.parse_hash' do
    it 'returns the normalized Ruby data structure' do
      path = create_zen_xmind(File.join(tmpdir, 'hash.xmind'), zen_simple_sheets)

      result = described_class.parse_hash(path)

      expect(result).to be_an(Array)
      expect(result.first['rootTopic']['title']).to eq('Central Topic')
    end
  end

  describe '.detect_version' do
    it 'detects modern XMind JSON packages' do
      path = create_zen_xmind(File.join(tmpdir, 'zen.xmind'), zen_simple_sheets)

      expect(described_class.detect_version(path)).to eq(:zen)
    end
  end
end
```

- [ ] **Step 2: Update `spec/spec_helper.rb` to require the new gem path**

Replace the top project require with:

```ruby
require 'xmind_to_json'
```

Keep the existing helper requires and RSpec configuration.

- [ ] **Step 3: Run the new API test to verify it fails**

Run:

```bash
bundle exec rspec spec/xmind_to_json_spec.rb
```

Expected: FAIL with `cannot load such file -- xmind_to_json` or `uninitialized constant XmindToJson`.

- [ ] **Step 4: Create version and error classes**

Create `lib/xmind_to_json/version.rb`:

```ruby
# frozen_string_literal: true

module XmindToJson
  VERSION = '0.1.0'
end
```

Create `lib/xmind_to_json/errors.rb`:

```ruby
# frozen_string_literal: true

module XmindToJson
  class Error < StandardError; end
  class FileNotFoundError < Error; end
  class InvalidFormatError < Error; end
  class EncryptedFileError < InvalidFormatError; end
  class ParseError < Error; end
end
```

- [ ] **Step 5: Create a temporary public entry point that exposes the planned API**

Create `lib/xmind_to_json.rb`:

```ruby
# frozen_string_literal: true

require 'json'
require 'xmind_to_json/version'
require 'xmind_to_json/errors'
require 'xmind_to_json/package_reader'
require 'xmind_to_json/zen_parser'
require 'xmind_to_json/legacy_parser'

module XmindToJson
  class << self
    def parse(source, pretty: false)
      data = parse_hash(source)
      pretty ? JSON.pretty_generate(data) : JSON.generate(data)
    end

    def parse_file(path, pretty: false)
      parse(path, pretty: pretty)
    end

    def parse_io(io, pretty: false)
      parse(io, pretty: pretty)
    end

    def parse_upload(upload, pretty: false)
      parse(upload, pretty: pretty)
    end

    def parse_hash(source)
      package = PackageReader.read(source)
      parse_package(package)
    end

    def detect_version(source)
      PackageReader.read(source).format
    end

    private

    def parse_package(package)
      case package.format
      when :zen
        ZenParser.parse(package.content)
      when :legacy
        LegacyParser.parse(package.content)
      else
        raise InvalidFormatError, "Unsupported XMind format: #{package.format.inspect}"
      end
    end
  end
end
```

This will still fail until `PackageReader`, `ZenParser`, and `LegacyParser` exist under the new namespace.

- [ ] **Step 6: Create the canonical gemspec**

Create `xmind_to_json.gemspec`:

```ruby
# frozen_string_literal: true

lib = File.expand_path('lib', __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
require 'xmind_to_json/version'

Gem::Specification.new do |spec|
  spec.name          = 'xmind_to_json'
  spec.version       = XmindToJson::VERSION
  spec.authors       = ['hubery.cui']
  spec.email         = ['ranger_cui@163.com']

  spec.summary       = 'Convert XMind .xmind files to JSON'
  spec.description   = 'A Ruby gem that reads XMind .xmind ZIP containers, detects modern content.json or legacy content.xml, and returns normalized JSON for Ruby and Rails applications.'
  spec.homepage      = 'https://github.com/RangerCui/Xmind2Json'
  spec.license       = 'MIT'
  spec.required_ruby_version = '>= 2.5'

  spec.metadata = {
    'allowed_push_host' => 'https://rubygems.org',
    'homepage_uri' => spec.homepage,
    'source_code_uri' => spec.homepage,
    'changelog_uri' => "#{spec.homepage}/blob/main/README.md"
  }

  spec.files = Dir.chdir(__dir__) do
    `git ls-files -z`.split("\x0").reject do |f|
      f.match(%r{\A(?:spec|features|tmp|\.github)/}) || f.end_with?('.gem')
    end
  end
  spec.bindir        = 'exe'
  spec.executables   = %w[xmind_to_json xmind2json]
  spec.require_paths = ['lib']

  spec.add_runtime_dependency 'rubyzip', '>= 1.2', '< 3.0'
  spec.add_runtime_dependency 'rexml', '>= 3.0', '< 4.0'

  spec.add_development_dependency 'bundler', '>= 1.17', '< 3.0'
  spec.add_development_dependency 'rake', '>= 10.0', '< 14.0'
  spec.add_development_dependency 'rspec', '~> 3.0'
end
```

- [ ] **Step 7: Point Bundler at the new gemspec**

Update `Gemfile`:

```ruby
# frozen_string_literal: true

source 'https://rubygems.org'

gemspec name: 'xmind_to_json'
```

- [ ] **Step 8: Ignore release artifacts and private samples**

Create or update `.gitignore` with these lines while preserving existing useful ignores:

```gitignore
*.gem
.DS_Store
tmp/
coverage/
```

- [ ] **Step 9: Remove the old gemspec after the new one exists**

Run:

```bash
git rm Xmind2Json.gemspec
```

Expected: `rm 'Xmind2Json.gemspec'`.

- [ ] **Step 10: Run the targeted test**

Run:

```bash
bundle exec rspec spec/xmind_to_json_spec.rb
```

Expected: still FAIL because `PackageReader` and new parser paths are not implemented.

- [ ] **Step 11: Commit the skeleton**

Run:

```bash
git add .gitignore Gemfile lib/xmind_to_json.rb lib/xmind_to_json/version.rb lib/xmind_to_json/errors.rb xmind_to_json.gemspec spec/spec_helper.rb spec/xmind_to_json_spec.rb
git commit -m "Prepare canonical xmind_to_json gem skeleton" \
  -m "Constraint: Public release uses xmind_to_json/XmindToJson without Xmind2Json compatibility"
```

---

### Task 2: PackageReader ZIP Detection Layer

**Files:**
- Create: `lib/xmind_to_json/package_reader.rb`
- Create: `spec/package_reader_spec.rb`
- Modify: `spec/support/fixture_helper.rb`

- [ ] **Step 1: Add package fixture helpers**

Append these helpers to `spec/support/fixture_helper.rb`:

```ruby
  def create_xmind_with_entries(path, entries)
    Zip::OutputStream.open(path) do |zos|
      entries.each do |name, content|
        zos.put_next_entry(name)
        zos.write(content)
      end
    end
    path
  end

  def upload_like(path)
    payload = File.binread(path)
    Struct.new(:payload) do
      def read
        payload
      end

      def rewind
        nil
      end
    end.new(payload)
  end
```

Ensure the methods are inside `module FixtureHelper` before the final `end`.

- [ ] **Step 2: Write PackageReader specs**

Create `spec/package_reader_spec.rb`:

```ruby
# frozen_string_literal: true

require 'spec_helper'
require 'pathname'

RSpec.describe XmindToJson::PackageReader do
  describe '.read' do
    it 'reads root content.json as zen' do
      path = create_zen_xmind(File.join(tmpdir, 'root-json.xmind'), zen_simple_sheets)

      package = described_class.read(path)

      expect(package.format).to eq(:zen)
      expect(package.entry_name).to eq('content.json')
      expect(package.content).to include('Central Topic')
    end

    it 'reads nested content.json as zen' do
      path = create_xmind_with_entries(
        File.join(tmpdir, 'nested-json.xmind'),
        'workbook/content.json' => JSON.generate(zen_simple_sheets),
        'metadata.json' => '{}',
        'resources/image.png' => 'image-bytes'
      )

      package = described_class.read(path)

      expect(package.format).to eq(:zen)
      expect(package.entry_name).to eq('workbook/content.json')
    end

    it 'reads root content.xml as legacy' do
      path = create_legacy_xmind(File.join(tmpdir, 'root-xml.xmind'), legacy_simple_xml)

      package = described_class.read(path)

      expect(package.format).to eq(:legacy)
      expect(package.entry_name).to eq('content.xml')
      expect(package.content).to include('Central Topic')
    end

    it 'reads nested content.xml as legacy' do
      path = create_xmind_with_entries(
        File.join(tmpdir, 'nested-xml.xmind'),
        'folder/content.xml' => legacy_simple_xml,
        'manifest.json' => '{"file-entries":{}}'
      )

      package = described_class.read(path)

      expect(package.format).to eq(:legacy)
      expect(package.entry_name).to eq('folder/content.xml')
    end

    it 'prefers content.json when both JSON and XML exist' do
      path = create_xmind_with_entries(
        File.join(tmpdir, 'dual.xmind'),
        'content.xml' => legacy_simple_xml,
        'content.json' => JSON.generate(zen_simple_sheets)
      )

      package = described_class.read(path)

      expect(package.format).to eq(:zen)
      expect(package.entry_name).to eq('content.json')
    end

    it 'accepts Pathname sources' do
      path = create_zen_xmind(File.join(tmpdir, 'pathname.xmind'), zen_simple_sheets)

      package = described_class.read(Pathname.new(path))

      expect(package.format).to eq(:zen)
    end

    it 'accepts IO sources' do
      path = create_zen_xmind(File.join(tmpdir, 'io.xmind'), zen_simple_sheets)
      File.open(path, 'rb') do |file|
        package = described_class.read(file)
        expect(package.format).to eq(:zen)
      end
    end

    it 'accepts upload-like sources that respond to read' do
      path = create_zen_xmind(File.join(tmpdir, 'upload.xmind'), zen_simple_sheets)

      package = described_class.read(upload_like(path))

      expect(package.format).to eq(:zen)
    end

    it 'raises FileNotFoundError for missing files' do
      expect { described_class.read(File.join(tmpdir, 'missing.xmind')) }
        .to raise_error(XmindToJson::FileNotFoundError, /File not found/)
    end

    it 'raises InvalidFormatError for non-ZIP files' do
      path = create_non_zip_file(File.join(tmpdir, 'bad.xmind'))

      expect { described_class.read(path) }
        .to raise_error(XmindToJson::InvalidFormatError, /Cannot open as ZIP/)
    end

    it 'raises InvalidFormatError when no primary content file exists' do
      path = create_empty_zip(File.join(tmpdir, 'empty.xmind'))

      expect { described_class.read(path) }
        .to raise_error(XmindToJson::InvalidFormatError, /Neither content.json nor content.xml/)
    end
  end
end
```

- [ ] **Step 3: Run PackageReader specs and verify failure**

Run:

```bash
bundle exec rspec spec/package_reader_spec.rb
```

Expected: FAIL because `XmindToJson::PackageReader` is not implemented.

- [ ] **Step 4: Implement PackageReader**

Create `lib/xmind_to_json/package_reader.rb`:

```ruby
# frozen_string_literal: true

require 'pathname'
require 'stringio'
require 'zip'
require 'xmind_to_json/errors'

module XmindToJson
  class PackageReader
    CONTENT_JSON = 'content.json'
    CONTENT_XML = 'content.xml'

    Package = Struct.new(:format, :content, :entry_name, :entries)

    class << self
      def read(source)
        new(source).read
      end
    end

    def initialize(source)
      @source = source
    end

    def read
      open_zip do |zip_file|
        entries = zip_file.entries.reject(&:directory?)
        entry, format = locate_content(entries)
        raise InvalidFormatError, "Neither #{CONTENT_JSON} nor #{CONTENT_XML} found in XMind file" unless entry
        raise EncryptedFileError, "Encrypted XMind content is not supported: #{entry.name}" if entry.encrypted?

        Package.new(format, read_entry(entry), entry.name, entries.map(&:name))
      end
    end

    private

    attr_reader :source

    def locate_content(entries)
      root_json = entries.find { |entry| entry.name == CONTENT_JSON }
      return [root_json, :zen] if root_json

      nested_json = entries.find { |entry| File.basename(entry.name) == CONTENT_JSON }
      return [nested_json, :zen] if nested_json

      root_xml = entries.find { |entry| entry.name == CONTENT_XML }
      return [root_xml, :legacy] if root_xml

      nested_xml = entries.find { |entry| File.basename(entry.name) == CONTENT_XML }
      return [nested_xml, :legacy] if nested_xml

      [nil, nil]
    end

    def read_entry(entry)
      entry.get_input_stream.read
    rescue Zip::Error => e
      raise EncryptedFileError, "Cannot read XMind content entry #{entry.name}: #{e.message}"
    end

    def open_zip(&block)
      case source
      when String, Pathname
        open_path(source.to_s, &block)
      else
        open_io_like(source, &block)
      end
    end

    def open_path(path, &block)
      raise FileNotFoundError, "File not found: #{path}" unless File.exist?(path)

      Zip::File.open(path, &block)
    rescue Zip::Error => e
      raise InvalidFormatError, "Cannot open as ZIP: #{e.message}"
    end

    def open_io_like(io, &block)
      raise ArgumentError, "source must be a file path or IO-like object, got #{source.class}" unless io.respond_to?(:read)

      io.rewind if io.respond_to?(:rewind)
      Zip::File.open_buffer(StringIO.new(io.read), &block)
    rescue Zip::Error => e
      raise InvalidFormatError, "Cannot read as ZIP: #{e.message}"
    end
  end
end
```

- [ ] **Step 5: Run PackageReader specs and verify pass**

Run:

```bash
bundle exec rspec spec/package_reader_spec.rb
```

Expected: PASS, all PackageReader examples green.

- [ ] **Step 6: Commit PackageReader**

Run:

```bash
git add lib/xmind_to_json/package_reader.rb spec/package_reader_spec.rb spec/support/fixture_helper.rb
git commit -m "Add XMind package reader" \
  -m "Constraint: .xmind files are ZIP containers and JSON content wins when both JSON and XML are present"
```

---

### Task 3: Move and Normalize Parsers Under XmindToJson

**Files:**
- Create: `lib/xmind_to_json/zen_parser.rb`
- Create: `lib/xmind_to_json/legacy_parser.rb`
- Modify: `spec/zen_parser_spec.rb`
- Modify: `spec/legacy_parser_spec.rb`
- Remove after replacement: `lib/Xmind2Json/zen_parser.rb`
- Remove after replacement: `lib/Xmind2Json/legacy_parser.rb`
- Remove after replacement: `lib/Xmind2Json/errors.rb`
- Remove after replacement: `lib/Xmind2Json/version.rb`
- Remove after replacement: `lib/Xmind2Json.rb`

- [ ] **Step 1: Update parser specs to the new constants**

In `spec/zen_parser_spec.rb`, replace:

```ruby
RSpec.describe Xmind2Json::ZenParser do
```

with:

```ruby
RSpec.describe XmindToJson::ZenParser do
```

Replace all `Xmind2Json::ParseError` references with `XmindToJson::ParseError`.

In `spec/legacy_parser_spec.rb`, replace:

```ruby
RSpec.describe Xmind2Json::LegacyParser do
```

with:

```ruby
RSpec.describe XmindToJson::LegacyParser do
```

Replace all `Xmind2Json::ParseError` references with `XmindToJson::ParseError`.

- [ ] **Step 2: Run parser specs and verify failure**

Run:

```bash
bundle exec rspec spec/zen_parser_spec.rb spec/legacy_parser_spec.rb
```

Expected: FAIL because parser files are not implemented under `XmindToJson` yet.

- [ ] **Step 3: Create ZenParser under the new namespace**

Create `lib/xmind_to_json/zen_parser.rb`:

```ruby
# frozen_string_literal: true

require 'json'
require 'xmind_to_json/errors'

module XmindToJson
  class ZenParser
    class << self
      def parse(content_json)
        parsed = JSON.parse(content_json)
        parsed = parsed['sheets'] if parsed.is_a?(Hash) && parsed['sheets'].is_a?(Array)
        raise ParseError, "content.json top-level must be an Array, got #{parsed.class}" unless parsed.is_a?(Array)

        parsed.map { |sheet| normalize_sheet(sheet) }
      rescue JSON::ParserError => e
        raise ParseError, "JSON parse failed: #{e.message}"
      end

      private

      def normalize_sheet(sheet)
        raise ParseError, "content.json sheet entries must be Hashes, got #{sheet.class}" unless sheet.is_a?(Hash)

        result = sheet.dup
        root = sheet['rootTopic'] || sheet['topic']
        result.delete('topic')
        result['rootTopic'] = normalize_topic(root) if root
        result['relationships'] = normalize_relationships(sheet['relationships']) if sheet.key?('relationships')
        result
      end

      def normalize_topic(topic)
        raise ParseError, "topic entries must be Hashes, got #{topic.class}" unless topic.is_a?(Hash)

        result = topic.dup
        result['children'] = normalize_children(topic['children']) if topic['children']
        result['notes'] = normalize_notes(topic['notes']) if topic['notes']
        result['labels'] = normalize_labels(topic['labels']) if topic['labels']
        result['markers'] = normalize_markers(topic['markers']) if topic['markers']
        result['boundaries'] = normalize_hash_array(topic['boundaries']) if topic['boundaries']
        result['summaries'] = normalize_hash_array(topic['summaries']) if topic['summaries']
        result
      end

      def normalize_children(children)
        return { 'attached' => normalize_topic_array(children) } if children.is_a?(Array)
        return {} unless children.is_a?(Hash)

        children.each_with_object({}) do |(type, topics), memo|
          list = normalize_topic_array(topics)
          memo[type] = list unless list.empty?
        end
      end

      def normalize_topic_array(topics)
        Array(topics).each_with_object([]) do |topic, memo|
          memo << normalize_topic(topic) if topic.is_a?(Hash)
        end
      end

      def normalize_notes(notes)
        return { 'plain' => { 'content' => notes } } if notes.is_a?(String)
        return notes unless notes.is_a?(Hash)

        notes.each_with_object({}) do |(type, value), memo|
          memo[type] = value.is_a?(Hash) ? value : { 'content' => value.to_s }
        end
      end

      def normalize_labels(labels)
        Array(labels).each_with_object([]) do |label, memo|
          if label.is_a?(Hash)
            value = label['title'] || label['text'] || label['name']
            memo << value if value
          else
            memo << label
          end
        end
      end

      def normalize_markers(markers)
        Array(markers).each_with_object([]) do |marker, memo|
          normalized = if marker.is_a?(Hash)
                         marker.key?('markerId') ? marker : { 'markerId' => marker['markerId'] || marker['id'] }
                       else
                         { 'markerId' => marker.to_s }
                       end
          marker_id = normalized['markerId']
          memo << normalized unless marker_id.nil? || marker_id.empty?
        end
      end

      def normalize_hash_array(items)
        Array(items).each_with_object([]) do |item, memo|
          memo << item if item.is_a?(Hash)
        end
      end

      def normalize_relationships(relationships)
        Array(relationships).each_with_object([]) do |relationship, memo|
          next unless relationship.is_a?(Hash)

          normalized = relationship.dup
          normalized['end1Id'] ||= normalized.delete('end1') || normalized['fromTopicId']
          normalized['end2Id'] ||= normalized.delete('end2') || normalized['toTopicId']
          memo << normalized
        end
      end
    end
  end
end
```

- [ ] **Step 4: Create LegacyParser under the new namespace**

Run this exact migration script so the existing XML behavior is preserved while the namespace and require path change:

```bash
cp lib/Xmind2Json/legacy_parser.rb lib/xmind_to_json/legacy_parser.rb
python3 - <<'PY'
from pathlib import Path
path = Path('lib/xmind_to_json/legacy_parser.rb')
text = path.read_text()
text = text.replace("require 'rexml/document'\n", "require 'rexml/document'\nrequire 'xmind_to_json/errors'\n")
text = text.replace('module Xmind2Json', 'module XmindToJson')
path.write_text(text)
PY
ruby -c lib/xmind_to_json/legacy_parser.rb
```

Expected: `Syntax OK`.

- [ ] **Step 5: Run parser specs and verify pass**

Run:

```bash
bundle exec rspec spec/zen_parser_spec.rb spec/legacy_parser_spec.rb
```

Expected: PASS.

- [ ] **Step 6: Remove old parser files after new parser specs pass**

Run:

```bash
git rm lib/Xmind2Json.rb lib/Xmind2Json/errors.rb lib/Xmind2Json/legacy_parser.rb lib/Xmind2Json/version.rb lib/Xmind2Json/zen_parser.rb
```

Expected: all old `Xmind2Json` library files removed from git.

- [ ] **Step 7: Run full specs**

Run:

```bash
bundle exec rspec
```

Expected: FAIL only in old `spec/xmind2json_spec.rb` if it still references `Xmind2Json`.

- [ ] **Step 8: Commit parser migration**

Run:

```bash
git add lib/xmind_to_json/zen_parser.rb lib/xmind_to_json/legacy_parser.rb spec/zen_parser_spec.rb spec/legacy_parser_spec.rb
git commit -m "Move parsers under XmindToJson" \
  -m "Constraint: Public release must not expose the old Xmind2Json namespace"
```

---

### Task 4: Public API Integration and Legacy Spec Rename

**Files:**
- Modify: `lib/xmind_to_json.rb`
- Rename: `spec/xmind2json_spec.rb` to `spec/xmind_to_json_integration_spec.rb`
- Modify: `spec/xmind_to_json_integration_spec.rb`

- [ ] **Step 1: Rename the integration spec**

Run:

```bash
git mv spec/xmind2json_spec.rb spec/xmind_to_json_integration_spec.rb
```

- [ ] **Step 2: Update integration spec constants and JSON return expectations**

In `spec/xmind_to_json_integration_spec.rb`, replace:

```ruby
RSpec.describe Xmind2Json do
```

with:

```ruby
RSpec.describe XmindToJson do
```

For examples that expect parsed arrays from `.parse`, change them to `.parse_hash`. Add one explicit `.parse` JSON-string example:

```ruby
it 'returns JSON string from parse' do
  path = create_zen_xmind(File.join(tmpdir, 'json_string.xmind'), zen_simple_sheets)

  json = described_class.parse(path)

  expect(json).to be_a(String)
  expect(JSON.parse(json).first['title']).to eq('Sheet 1')
end
```

Replace error namespaces from `Xmind2Json::` to `XmindToJson::`.

- [ ] **Step 3: Add semantic wrapper specs**

Append this describe block to `spec/xmind_to_json_spec.rb`:

```ruby
  describe 'semantic wrappers' do
    it 'parse_file returns JSON' do
      path = create_zen_xmind(File.join(tmpdir, 'file.xmind'), zen_simple_sheets)

      expect(JSON.parse(described_class.parse_file(path)).first['title']).to eq('Sheet 1')
    end

    it 'parse_io returns JSON' do
      path = create_zen_xmind(File.join(tmpdir, 'io.xmind'), zen_simple_sheets)

      File.open(path, 'rb') do |file|
        expect(JSON.parse(described_class.parse_io(file)).first['title']).to eq('Sheet 1')
      end
    end

    it 'parse_upload returns JSON' do
      path = create_zen_xmind(File.join(tmpdir, 'upload.xmind'), zen_simple_sheets)

      expect(JSON.parse(described_class.parse_upload(upload_like(path))).first['title']).to eq('Sheet 1')
    end
  end
```

- [ ] **Step 4: Run API and integration specs**

Run:

```bash
bundle exec rspec spec/xmind_to_json_spec.rb spec/xmind_to_json_integration_spec.rb
```

Expected: PASS.

- [ ] **Step 5: Run full specs**

Run:

```bash
bundle exec rspec
```

Expected: PASS.

- [ ] **Step 6: Commit API integration**

Run:

```bash
git add lib/xmind_to_json.rb spec/xmind_to_json_spec.rb spec/xmind_to_json_integration_spec.rb
git commit -m "Expose JSON-first public API" \
  -m "Constraint: parse returns JSON strings while parse_hash returns Array<Hash> for Rails callers"
```

---

### Task 5: CLI Executables

**Files:**
- Create: `lib/xmind_to_json/cli.rb`
- Create: `exe/xmind_to_json`
- Create: `exe/xmind2json`
- Create: `spec/cli_spec.rb`
- Remove after replacement: `bin/xmind2json.rb`

- [ ] **Step 1: Write CLI specs**

Create `spec/cli_spec.rb`:

```ruby
# frozen_string_literal: true

require 'spec_helper'
require 'open3'
require 'json'

RSpec.describe 'CLI' do
  def run_cli(*args)
    Open3.capture3({ 'RUBYLIB' => File.expand_path('../lib', __dir__) }, RbConfig.ruby, File.join(__dir__, '..', 'exe', 'xmind_to_json'), *args)
  end

  it 'prints pretty JSON by default' do
    path = create_zen_xmind(File.join(tmpdir, 'cli.xmind'), zen_simple_sheets)

    stdout, stderr, status = run_cli(path)

    expect(status.exitstatus).to eq(0)
    expect(stderr).to eq('')
    expect(stdout).to include("\n")
    expect(JSON.parse(stdout).first['title']).to eq('Sheet 1')
  end

  it 'prints compact JSON with --compact' do
    path = create_zen_xmind(File.join(tmpdir, 'compact.xmind'), zen_simple_sheets)

    stdout, stderr, status = run_cli(path, '--compact')

    expect(status.exitstatus).to eq(0)
    expect(stderr).to eq('')
    expect(stdout.strip).not_to include("\n")
    expect(JSON.parse(stdout).first['title']).to eq('Sheet 1')
  end

  it 'prints version' do
    stdout, stderr, status = run_cli('--version')

    expect(status.exitstatus).to eq(0)
    expect(stderr).to eq('')
    expect(stdout).to include(XmindToJson::VERSION)
  end

  it 'prints help' do
    stdout, stderr, status = run_cli('--help')

    expect(status.exitstatus).to eq(0)
    expect(stderr).to eq('')
    expect(stdout).to include('Usage: xmind_to_json [options] FILE')
  end

  it 'returns non-zero for invalid input' do
    path = create_non_zip_file(File.join(tmpdir, 'bad.xmind'))

    stdout, stderr, status = run_cli(path)

    expect(status.exitstatus).to eq(1)
    expect(stdout).to eq('')
    expect(stderr).to include('Error:')
  end
end
```

- [ ] **Step 2: Run CLI specs and verify failure**

Run:

```bash
bundle exec rspec spec/cli_spec.rb
```

Expected: FAIL because `exe/xmind_to_json` does not exist.

- [ ] **Step 3: Implement shared CLI class**

Create `lib/xmind_to_json/cli.rb`:

```ruby
# frozen_string_literal: true

require 'optparse'
require 'xmind_to_json'

module XmindToJson
  class CLI
    class << self
      def start(argv, stdout: $stdout, stderr: $stderr)
        new(argv, stdout, stderr).start
      end
    end

    def initialize(argv, stdout, stderr)
      @argv = argv.dup
      @stdout = stdout
      @stderr = stderr
      @compact = false
    end

    def start
      parser.parse!(argv)
      return print_version if version_requested?
      return print_help(parser) if help_requested?

      path = argv.shift
      unless path
        stderr.puts parser
        return 1
      end

      stdout.puts XmindToJson.parse(path, pretty: !compact)
      0
    rescue XmindToJson::Error, ArgumentError => e
      stderr.puts "Error: #{e.message}"
      1
    end

    private

    attr_reader :argv, :stdout, :stderr, :compact

    def parser
      @parser ||= OptionParser.new do |opts|
        opts.banner = 'Usage: xmind_to_json [options] FILE'
        opts.on('--compact', 'Print compact JSON') { @compact = true }
        opts.on('--version', 'Print version') { @version_requested = true }
        opts.on('-h', '--help', 'Print help') { @help_requested = true }
      end
    end

    def version_requested?
      @version_requested == true
    end

    def help_requested?
      @help_requested == true
    end

    def print_version
      stdout.puts XmindToJson::VERSION
      0
    end

    def print_help(option_parser)
      stdout.puts option_parser
      0
    end
  end
end
```

- [ ] **Step 4: Create executables**

Create `exe/xmind_to_json`:

```ruby
#!/usr/bin/env ruby
# frozen_string_literal: true

require 'xmind_to_json/cli'

exit XmindToJson::CLI.start(ARGV)
```

Create `exe/xmind2json`:

```ruby
#!/usr/bin/env ruby
# frozen_string_literal: true

require 'xmind_to_json/cli'

exit XmindToJson::CLI.start(ARGV)
```

Run:

```bash
chmod +x exe/xmind_to_json exe/xmind2json
```

- [ ] **Step 5: Remove old bin CLI**

Run:

```bash
git rm bin/xmind2json.rb
```

Expected: `rm 'bin/xmind2json.rb'`.

- [ ] **Step 6: Run CLI specs**

Run:

```bash
bundle exec rspec spec/cli_spec.rb
```

Expected: PASS.

- [ ] **Step 7: Commit CLI**

Run:

```bash
git add lib/xmind_to_json/cli.rb exe/xmind_to_json exe/xmind2json spec/cli_spec.rb
git commit -m "Add xmind_to_json command line tools" \
  -m "Constraint: CLI defaults to pretty JSON while the Ruby API defaults to compact JSON"
```

---

### Task 6: Documentation and CI

**Files:**
- Modify: `README.md`
- Modify: `README_CN.md`
- Create: `.github/workflows/ci.yml`
- Modify: `AGENTS.md` only if contributor instructions need updated commands

- [ ] **Step 1: Update README API examples**

In `README.md`, ensure the usage section contains this exact API block:

```markdown
## Usage

```ruby
require "xmind_to_json"

json = XmindToJson.parse("/path/to/mindmap.xmind")
pretty_json = XmindToJson.parse("/path/to/mindmap.xmind", pretty: true)
data = XmindToJson.parse_hash("/path/to/mindmap.xmind")
version = XmindToJson.detect_version("/path/to/mindmap.xmind")
```

`parse` returns a JSON string. `parse_hash` returns `Array<Hash>` for Rails JSONB storage or application-level processing.
```

- [ ] **Step 2: Add Rails usage to README**

Add this section to `README.md`:

```markdown
## Rails Usage

```ruby
class MindmapImport
  def initialize(upload)
    @upload = upload
  end

  def call
    XmindToJson.parse_hash(@upload)
  rescue XmindToJson::Error => e
    Rails.logger.warn("XMind import failed: #{e.message}")
    raise
  end
end
```

For ActiveStorage blobs, pass an opened file or IO-like object:

```ruby
record.file.open do |file|
  data = XmindToJson.parse_hash(file)
end
```
```

- [ ] **Step 3: Add CLI docs to README**

Add this section to `README.md`:

```markdown
## CLI

```bash
xmind_to_json mindmap.xmind
xmind_to_json mindmap.xmind --compact
xmind2json mindmap.xmind > mindmap.json
xmind_to_json --version
xmind_to_json --help
```

The CLI prints pretty JSON by default. Use `--compact` for single-line JSON.
```

- [ ] **Step 4: Add release validation docs to README**

Add this section to `README.md`:

```markdown
## Release Validation

```bash
bundle exec rspec
bundle exec rake
gem build xmind_to_json.gemspec
gem install ./xmind_to_json-0.1.0.gem --local --no-document
ruby -rxmind_to_json -e 'puts XmindToJson::VERSION'
```

Do not commit generated `.gem` files or private `.xmind` samples.
```

- [ ] **Step 5: Update Chinese README consistently**

In `README_CN.md`, mirror the public names and commands:

```markdown
```ruby
require "xmind_to_json"

json = XmindToJson.parse("/path/to/mindmap.xmind")
data = XmindToJson.parse_hash("/path/to/mindmap.xmind")
```

`parse` 返回 JSON 字符串，`parse_hash` 返回 `Array<Hash>`。
```

Also include CLI examples with `xmind_to_json` and `xmind2json`.

- [ ] **Step 6: Add CI workflow**

Create `.github/workflows/ci.yml`:

```yaml
name: CI

on:
  push:
    branches: [main]
  pull_request:

jobs:
  test:
    runs-on: ubuntu-latest
    strategy:
      fail-fast: false
      matrix:
        ruby: ['2.5', '2.7', '3.0', '3.2', '3.3']
    steps:
      - uses: actions/checkout@v4
      - uses: ruby/setup-ruby@v1
        with:
          ruby-version: ${{ matrix.ruby }}
          bundler-cache: true
      - run: bundle exec rake
      - run: gem build xmind_to_json.gemspec
```

- [ ] **Step 7: Run docs and CI-adjacent checks**

Run:

```bash
bundle exec rspec
gem build xmind_to_json.gemspec
```

Expected: both PASS.

- [ ] **Step 8: Commit docs and CI**

Run:

```bash
git add README.md README_CN.md .github/workflows/ci.yml .gitignore AGENTS.md
git commit -m "Document xmind_to_json release workflow" \
  -m "Constraint: Public release requires CI, Rails examples, CLI docs, and local release validation before gem push"
```

If `AGENTS.md` was not modified, omit it from `git add`.

---

### Task 7: Packaging, Installed Gem Smoke Test, and Cleanup

**Files:**
- Modify: `xmind_to_json.gemspec` if packaging smoke fails
- Modify: `Gemfile.lock` if dependency resolution changes
- Remove generated local package after testing: `xmind_to_json-0.1.0.gem`

- [ ] **Step 1: Run full test suite**

Run:

```bash
bundle exec rspec
bundle exec rake
```

Expected: both report all examples passing with `0 failures`.

- [ ] **Step 2: Build the gem**

Run:

```bash
gem build xmind_to_json.gemspec
```

Expected: output includes:

```text
Successfully built RubyGem
Name: xmind_to_json
Version: 0.1.0
File: xmind_to_json-0.1.0.gem
```

- [ ] **Step 3: Inspect gem contents**

Run:

```bash
gem contents ./xmind_to_json-0.1.0.gem 2>/dev/null || tar -tf xmind_to_json-0.1.0.gem
```

If `gem contents` cannot inspect a local `.gem` on this RubyGems version, run:

```bash
gem specification ./xmind_to_json-0.1.0.gem files
```

Expected file list includes:

```text
lib/xmind_to_json.rb
lib/xmind_to_json/version.rb
lib/xmind_to_json/errors.rb
lib/xmind_to_json/package_reader.rb
lib/xmind_to_json/zen_parser.rb
lib/xmind_to_json/legacy_parser.rb
lib/xmind_to_json/cli.rb
exe/xmind_to_json
exe/xmind2json
README.md
LICENSE
```

- [ ] **Step 4: Install local gem**

Run:

```bash
gem install ./xmind_to_json-0.1.0.gem --local --no-document
```

Expected: `Successfully installed xmind_to_json-0.1.0`.

- [ ] **Step 5: Run installed require smoke test**

Run from outside the repository so Ruby cannot accidentally load local files:

```bash
cd /tmp && ruby -rxmind_to_json -e 'puts XmindToJson::VERSION'
```

Expected:

```text
0.1.0
```

- [ ] **Step 6: Run installed executable smoke test**

Run:

```bash
xmind_to_json --version
xmind2json --version
```

Expected both print:

```text
0.1.0
```

- [ ] **Step 7: Remove generated gem artifact from working tree**

Run:

```bash
rm -f xmind_to_json-0.1.0.gem Xmind2Json-0.1.0.gem
```

Expected: no `.gem` files remain in `git status --short`.

- [ ] **Step 8: Commit packaging fixes if any files changed**

Run:

```bash
git status --short
```

If packaging fixes changed tracked files, commit them:

```bash
git add xmind_to_json.gemspec Gemfile.lock .gitignore
git commit -m "Verify packaged gem loads after install" \
  -m "Constraint: gem build alone is insufficient because git ls-files can omit untracked library files"
```

If no tracked files changed, do not create an empty commit.

---

### Task 8: Release Commit and Local Tag

**Files:**
- No required file changes unless final validation reveals a release-blocking issue.

- [ ] **Step 1: Verify clean release status except intentional ignored files**

Run:

```bash
git status --short
```

Expected: no uncommitted tracked changes. Ignored build outputs should not appear.

- [ ] **Step 2: Run final validation commands**

Run:

```bash
bundle exec rspec
bundle exec rake
gem build xmind_to_json.gemspec
gem install ./xmind_to_json-0.1.0.gem --local --no-document
cd /tmp && ruby -rxmind_to_json -e 'puts XmindToJson::VERSION'
```

Expected:

```text
0.1.0
```

- [ ] **Step 3: Remove generated gem artifact again**

Run from the repository root:

```bash
rm -f xmind_to_json-0.1.0.gem
```

- [ ] **Step 4: Create release commit if final validation changed tracked files**

Run:

```bash
git status --short
```

If tracked files changed, commit them with:

```bash
git add -u
git commit -m "Prepare xmind_to_json v0.1.0 release" \
  -m "Constraint: Release-ready state stops before gem push\nConfidence: high\nScope-risk: moderate\nTested: bundle exec rspec; bundle exec rake; gem build; local gem install; installed require smoke\nNot-tested: RubyGems push"
```

If no tracked files changed, use the latest implementation commit as the release commit.

- [ ] **Step 5: Create local tag**

Run:

```bash
git tag -a v0.1.0 -m "xmind_to_json v0.1.0"
```

Expected: `git tag --list v0.1.0` prints `v0.1.0`.

- [ ] **Step 6: Report release handoff commands**

Include these commands in the final implementation report, but do not run them:

```bash
git push origin HEAD
git push origin v0.1.0
gem push xmind_to_json-0.1.0.gem
```

---

## Self-Review Notes

- Spec coverage: naming, API, package reader, parser split, errors, CLI, tests, CI, local release validation, and tag creation are covered by Tasks 1-8.
- Placeholder scan target: this plan has no placeholder markers and no vague edge-case instructions.
- Type consistency: public API consistently uses `parse`, `parse_file`, `parse_io`, `parse_upload`, `parse_hash`, and `detect_version`; parser output is consistently `Array<Hash>`; JSON string generation is only in the public API and CLI.
