# frozen_string_literal: true

require 'json'
require 'pathname'
require 'stringio'
require 'tmpdir'
require 'fileutils'
require 'zip'
require 'xmind_to_json/errors'
require 'xmind_to_json/package_reader'
require_relative 'support/fixture_helper'

RSpec.describe XmindToJson::PackageReader do
  include FixtureHelper

  let(:tmpdir) { Dir.mktmpdir }

  after do
    FileUtils.remove_entry(tmpdir)
  end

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

    it 'ignores thumbnail assets when selecting content entries' do
      path = create_xmind_with_entries(
        File.join(tmpdir, 'with-thumbnails.xmind'),
        'Thumbnails/thumbnail.png' => 'png-bytes',
        'content.json' => JSON.generate(zen_simple_sheets),
        'resources/icon.svg' => '<svg />'
      )

      package = described_class.read(path)

      expect(package.format).to eq(:zen)
      expect(package.entry_name).to eq('content.json')
      expect(package.entries).to include('Thumbnails/thumbnail.png')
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

    it 'accepts StringIO sources' do
      path = create_zen_xmind(File.join(tmpdir, 'string-io.xmind'), zen_simple_sheets)
      payload = File.binread(path)

      package = described_class.read(StringIO.new(payload))

      expect(package.format).to eq(:zen)
      expect(package.entry_name).to eq('content.json')
    end

    it 'accepts upload-like sources that respond to read' do
      path = create_zen_xmind(File.join(tmpdir, 'upload.xmind'), zen_simple_sheets)

      package = described_class.read(upload_like(path))

      expect(package.format).to eq(:zen)
    end

    it 'raises EncryptedFileError when selected content entry is encrypted' do
      entry = instance_double(
        Zip::Entry,
        name: 'content.json',
        directory?: false,
        encrypted?: true
      )
      zip_file = instance_double(Zip::File, entries: [entry])
      reader = described_class.new('unused')
      allow(reader).to receive(:open_zip).and_yield(zip_file)

      expect { reader.read }
        .to raise_error(XmindToJson::EncryptedFileError, /Encrypted XMind content is not supported/)
    end

    it 'raises EncryptedFileError when gp_flags marks selected entry as encrypted' do
      entry = Struct.new(:name, :gp_flags) do
        def directory?
          false
        end
      end.new('content.json', 0x1)
      zip_file = instance_double(Zip::File, entries: [entry])
      reader = described_class.new('unused')
      allow(reader).to receive(:open_zip).and_yield(zip_file)

      expect { reader.read }
        .to raise_error(XmindToJson::EncryptedFileError, /Encrypted XMind content is not supported/)
    end

    it 'raises InvalidFormatError when non-encrypted selected entry cannot be read' do
      stream = instance_double('ZipInputStream')
      allow(stream).to receive(:read).and_raise(Zip::Error, 'corrupt entry data')
      entry = instance_double(
        Zip::Entry,
        name: 'content.json',
        directory?: false,
        encrypted?: false,
        gp_flags: 0,
        get_input_stream: stream
      )
      zip_file = instance_double(Zip::File, entries: [entry])
      reader = described_class.new('unused')
      allow(reader).to receive(:open_zip).and_yield(zip_file)

      expect { reader.read }
        .to raise_error(XmindToJson::InvalidFormatError, /Cannot read XMind content entry content\.json: corrupt entry data/)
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
