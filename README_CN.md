# xmind_to_json

一个将 XMind 思维导图文件（`.xmind`）转换为 JSON 的 Ruby Gem，支持 Zen（`content.json`）和 Legacy（`content.xml`）两种包格式，并输出统一结构。

[English](README.md)

## 安装

在 Gemfile 中添加：

```ruby
gem "xmind_to_json"
```

然后执行：

```bash
bundle install
```

或直接安装：

```bash
gem install xmind_to_json
```

## 使用

```ruby
require "xmind_to_json"

json = XmindToJson.parse("/path/to/mindmap.xmind")
pretty_json = XmindToJson.parse("/path/to/mindmap.xmind", pretty: true)
data = XmindToJson.parse_hash("/path/to/mindmap.xmind")
version = XmindToJson.detect_version("/path/to/mindmap.xmind")
```

`parse` 返回 JSON 字符串，`parse_hash` 返回 `Array<Hash>`，适合 Rails JSONB 存储或业务层处理。

## Rails 用法

```ruby
class MindmapImport
  def initialize(upload)
    @upload = upload
  end

  def call
    XmindToJson.parse_hash(@upload)
  rescue XmindToJson::Error => e
    Rails.logger.warn("XMind 导入失败: #{e.message}")
    raise
  end
end
```

ActiveStorage Blob 可传入打开后的文件对象：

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

CLI 默认输出 pretty JSON，使用 `--compact` 输出单行 JSON。

## 发布前验证

```bash
bundle exec rspec
bundle exec rake
gem build xmind_to_json.gemspec
gem install ./xmind_to_json-0.1.0.gem --local --no-document
ruby -rxmind_to_json -e 'puts XmindToJson::VERSION'
```

不要提交生成的 `.gem` 文件和私有 `.xmind` 样本。

## 许可证

[MIT](LICENSE)
