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
