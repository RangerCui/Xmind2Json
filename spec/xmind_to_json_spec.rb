# frozen_string_literal: true

require 'spec_helper'
require 'json'

RSpec.describe XmindToJson do
  let(:tmpdir) { Dir.mktmpdir }

  after do
    FileUtils.remove_entry(tmpdir)
  end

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

  describe '.detect_version' do
    it 'detects modern XMind JSON packages' do
      path = create_zen_xmind(File.join(tmpdir, 'zen.xmind'), zen_simple_sheets)

      expect(described_class.detect_version(path)).to eq(:zen)
    end
  end
end
