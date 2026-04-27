# frozen_string_literal: true

require 'spec_helper'
require 'stringio'
require 'pathname'

RSpec.describe XmindToJson do
  let(:tmpdir) { Dir.mktmpdir }
  after { FileUtils.remove_entry(tmpdir) }

  describe '.parse' do
    context 'Zen format (content.json)' do
      it 'parses a simple Zen file from file path' do
        path = create_zen_xmind(File.join(tmpdir, 'simple.xmind'), zen_simple_sheets)
        result = described_class.parse_hash(path)

        expect(result).to be_an(Array)
        expect(result.size).to eq(1)
        expect(result.first['title']).to eq('Sheet 1')
        expect(result.first['rootTopic']['title']).to eq('Central Topic')
      end

      it 'parses a multi-sheet Zen file' do
        path = create_zen_xmind(File.join(tmpdir, 'multi.xmind'), zen_multi_sheet_data)
        result = described_class.parse_hash(path)

        expect(result.size).to eq(2)
        expect(result.map { |s| s['title'] }).to eq(['Sheet 1', 'Sheet 2'])
      end

      it 'parses a Zen file with rich content' do
        path = create_zen_xmind(File.join(tmpdir, 'rich.xmind'), zen_rich_sheets)
        result = described_class.parse_hash(path)
        root = result.first['rootTopic']

        expect(root['notes']['plain']['content']).to eq('Some notes here')
        expect(root['labels']).to eq(['Label A'])
        expect(root['markers'].first['markerId']).to eq('priority-1')
      end

      it 'finds content.json when an exporter stores it in a nested folder' do
        path = File.join(tmpdir, 'nested_zen.xmind')
        Zip::OutputStream.open(path) do |zos|
          zos.put_next_entry('workbook/content.json')
          zos.write(JSON.generate(zen_simple_sheets))
        end

        expect(described_class.detect_version(path)).to eq(:zen)
        expect(described_class.parse_hash(path).first['title']).to eq('Sheet 1')
      end

      it 'returns JSON string from parse' do
        path = create_zen_xmind(File.join(tmpdir, 'json_string.xmind'), zen_simple_sheets)

        json = described_class.parse(path)

        expect(json).to be_a(String)
        expect(JSON.parse(json).first['title']).to eq('Sheet 1')
      end

      it 'parses from Pathname for Rails-friendly callers' do
        path = create_zen_xmind(File.join(tmpdir, 'pathname.xmind'), zen_simple_sheets)

        result = described_class.parse_hash(Pathname.new(path))

        expect(result.first['rootTopic']['title']).to eq('Central Topic')
      end

      it 'parses from generic IO-like upload objects' do
        path = create_zen_xmind(File.join(tmpdir, 'upload.xmind'), zen_simple_sheets)
        upload = Struct.new(:payload) do
          def read
            payload
          end
        end.new(File.binread(path))

        result = described_class.parse_hash(upload)

        expect(result.first['title']).to eq('Sheet 1')
      end

      it 'parses a Zen file from IO object' do
        path = create_zen_xmind(File.join(tmpdir, 'io.xmind'), zen_simple_sheets)
        io = StringIO.new(File.read(path, mode: 'rb'))
        result = described_class.parse_hash(io)

        expect(result.size).to eq(1)
        expect(result.first['rootTopic']['title']).to eq('Central Topic')
      end
    end

    context 'Legacy format (content.xml)' do
      it 'parses a simple Legacy file from file path' do
        path = create_legacy_xmind(File.join(tmpdir, 'legacy.xmind'), legacy_simple_xml)
        result = described_class.parse_hash(path)

        expect(result).to be_an(Array)
        expect(result.size).to eq(1)
        expect(result.first['title']).to eq('Sheet 1')
        expect(result.first['rootTopic']['title']).to eq('Central Topic')
      end

      it 'parses a multi-sheet Legacy file' do
        path = create_legacy_xmind(File.join(tmpdir, 'multi_legacy.xmind'), legacy_multi_sheet_xml)
        result = described_class.parse_hash(path)

        expect(result.size).to eq(2)
        expect(result.map { |s| s['title'] }).to eq(['Sheet 1', 'Sheet 2'])
      end

      it 'parses a Legacy file with rich content' do
        path = create_legacy_xmind(File.join(tmpdir, 'rich_legacy.xmind'), legacy_rich_xml)
        result = described_class.parse_hash(path)
        root = result.first['rootTopic']

        expect(root['href']).to eq('https://example.com')
        expect(root['notes']['plain']['content']).to eq('Plain text note')
        expect(root['labels']).to eq(%w[Important Review])
        expect(root['markers'].size).to eq(2)
      end

      it 'parses a deeply nested Legacy file' do
        path = create_legacy_xmind(File.join(tmpdir, 'deep.xmind'), legacy_deep_nesting_xml)
        result = described_class.parse_hash(path)
        root = result.first['rootTopic']

        current = root
        (1..4).each do |level|
          current = current['children']['attached'].first
          expect(current['title']).to eq("Level #{level}")
        end
      end

      it 'finds content.xml when an exporter stores it in a nested folder' do
        path = File.join(tmpdir, 'nested_legacy.xmind')
        Zip::OutputStream.open(path) do |zos|
          zos.put_next_entry('workbook/content.xml')
          zos.write(legacy_simple_xml)
        end

        expect(described_class.detect_version(path)).to eq(:legacy)
        expect(described_class.parse_hash(path).first['rootTopic']['title']).to eq('Central Topic')
      end

      it 'parses a Legacy file from IO object' do
        path = create_legacy_xmind(File.join(tmpdir, 'io_legacy.xmind'), legacy_simple_xml)
        io = StringIO.new(File.read(path, mode: 'rb'))
        result = described_class.parse_hash(io)

        expect(result.size).to eq(1)
        expect(result.first['rootTopic']['title']).to eq('Central Topic')
      end
    end

    context 'version priority: prefers content.json when both exist' do
      it 'prefers content.json over content.xml' do
        path = File.join(tmpdir, 'dual.xmind')
        Zip::OutputStream.open(path) do |zos|
          zos.put_next_entry('content.json')
          zos.write(JSON.generate(zen_simple_sheets))
          zos.put_next_entry('content.xml')
          zos.write(legacy_simple_xml)
        end

        described_class.parse_hash(path)
        # Verify via version detection that Zen format was chosen
        expect(described_class.detect_version(path)).to eq(:zen)
      end
    end

    context 'error handling' do
      it 'raises FileNotFoundError when file does not exist' do
        expect { described_class.parse('/nonexistent/file.xmind') }
          .to raise_error(XmindToJson::FileNotFoundError, /File not found/)
      end

      it 'raises InvalidFormatError for non-ZIP files' do
        path = create_non_zip_file(File.join(tmpdir, 'bad.xmind'))
        expect { described_class.parse(path) }
          .to raise_error(XmindToJson::InvalidFormatError, /Cannot open as ZIP/)
      end

      it 'raises InvalidFormatError when ZIP has no content files' do
        path = create_empty_zip(File.join(tmpdir, 'empty.xmind'))
        expect { described_class.parse(path) }
          .to raise_error(XmindToJson::InvalidFormatError, /Neither.*found/)
      end

      it 'raises ArgumentError for invalid source type' do
        expect { described_class.parse(12345) }
          .to raise_error(ArgumentError, /must be a file path/)
      end
    end
  end

  describe '.detect_version' do
    it 'detects Zen format' do
      path = create_zen_xmind(File.join(tmpdir, 'zen.xmind'), zen_simple_sheets)
      expect(described_class.detect_version(path)).to eq(:zen)
    end

    it 'detects Legacy format' do
      path = create_legacy_xmind(File.join(tmpdir, 'legacy.xmind'), legacy_simple_xml)
      expect(described_class.detect_version(path)).to eq(:legacy)
    end
  end
end
