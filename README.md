# xmind_to_json

A Ruby gem that converts XMind mind map files (`.xmind`) into JSON with a unified structure across Zen (`content.json`) and Legacy (`content.xml`) formats.

[中文文档](README_CN.md)

## Installation

Add to your Gemfile:

```ruby
gem "xmind_to_json"
```

Then run:

```bash
bundle install
```

Or install directly:

```bash
gem install xmind_to_json
```

## Usage

```ruby
require "xmind_to_json"

json = XmindToJson.parse("/path/to/mindmap.xmind")
pretty_json = XmindToJson.parse("/path/to/mindmap.xmind", pretty: true)
data = XmindToJson.parse_hash("/path/to/mindmap.xmind")
version = XmindToJson.detect_version("/path/to/mindmap.xmind")
```

`parse` returns a JSON string. `parse_hash` returns `Array<Hash>` for Rails JSONB storage or application-level processing.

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

## CLI

```bash
xmind_to_json mindmap.xmind
xmind_to_json mindmap.xmind --compact
xmind2json mindmap.xmind > mindmap.json
xmind_to_json --version
xmind_to_json --help
```

The CLI prints pretty JSON by default. Use `--compact` for single-line JSON.

## Output Structure

Both Zen and Legacy parsing paths return `Array<Hash>` with sheets and recursive topic trees:

```json
[
  {
    "id": "sheet-001",
    "title": "Sheet 1",
    "rootTopic": {
      "id": "topic-root",
      "title": "Central Topic",
      "children": {
        "attached": [
          { "id": "topic-1", "title": "Main Topic 1" }
        ]
      }
    }
  }
]
```

## Error Handling

```ruby
begin
  json = XmindToJson.parse("mindmap.xmind")
rescue XmindToJson::FileNotFoundError
  # File does not exist
rescue XmindToJson::InvalidFormatError
  # Not a valid XMind package
rescue XmindToJson::ParseError
  # Malformed content.json/content.xml
end
```

## Release Validation

```bash
bundle exec rspec
bundle exec rake
gem build xmind_to_json.gemspec
gem install ./xmind_to_json-0.1.0.gem --local --no-document
ruby -rxmind_to_json -e 'puts XmindToJson::VERSION'
```

Do not commit generated `.gem` files or private `.xmind` samples.

## Development

```bash
bundle exec rspec
bundle exec rake
gem build xmind_to_json.gemspec
```

## License

[MIT](LICENSE)
