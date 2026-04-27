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
        raise EncryptedFileError, "Encrypted XMind content is not supported: #{entry.name}" if encrypted_entry?(entry)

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
      if encrypted_entry?(entry)
        raise EncryptedFileError, "Cannot read encrypted XMind content entry #{entry.name}: #{e.message}"
      end

      raise InvalidFormatError, "Cannot read XMind content entry #{entry.name}: #{e.message}"
    end

    def open_zip
      case source
      when String, Pathname
        open_path(source.to_s) { |zip_file| yield zip_file }
      else
        open_io_like(source) { |zip_file| yield zip_file }
      end
    end

    def open_path(path)
      raise FileNotFoundError, "File not found: #{path}" unless File.exist?(path)

      Zip::File.open(path) { |zip_file| yield zip_file }
    rescue Zip::Error => e
      raise InvalidFormatError, "Cannot open as ZIP: #{e.message}"
    end

    def open_io_like(io)
      unless io.respond_to?(:read)
        raise ArgumentError, "source must be a file path or IO-like object, got #{source.class}"
      end

      io.rewind if io.respond_to?(:rewind)
      if zip_buffer_compatible?(io)
        with_open_buffer(io) { |zip_file| yield zip_file }
      else
        payload = io.read.to_s
        with_open_buffer(StringIO.new(payload)) { |zip_file| yield zip_file }
      end
    rescue Zip::Error => e
      raise InvalidFormatError, "Cannot open as ZIP: #{e.message}"
    end

    def with_open_buffer(io)
      result = nil
      Zip::File.open_buffer(io) do |zip_file|
        result = yield zip_file
      end
      result
    end

    def zip_buffer_compatible?(io)
      Zip::File::IO_METHODS.all? { |method| io.respond_to?(method) }
    end

    def encrypted_entry?(entry)
      return entry.encrypted? if entry.respond_to?(:encrypted?)

      if entry.respond_to?(:gp_flags)
        return (entry.gp_flags.to_i & 0x1) == 0x1
      end

      false
    end
  end
end
