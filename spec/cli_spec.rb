# frozen_string_literal: true

require 'spec_helper'
require 'open3'
require 'json'
require 'rbconfig'

RSpec.describe 'CLI' do
  let(:tmpdir) { Dir.mktmpdir }

  after do
    FileUtils.remove_entry(tmpdir)
  end

  def run_cli(*args)
    Open3.capture3(
      { 'RUBYLIB' => File.expand_path('../lib', __dir__) },
      RbConfig.ruby,
      File.join(__dir__, '..', 'exe', 'xmind_to_json'),
      *args
    )
  end

  it 'prints pretty JSON by default' do
    path = create_zen_xmind(File.join(tmpdir, 'cli.xmind'), zen_simple_sheets)

    stdout, stderr, status = run_cli(path)

    expect(status.exitstatus).to eq(0)
    expect(stderr).to eq('')
    expect(stdout.lines.length).to be > 2
    expect(stdout).to include('  "id"')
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

  it 'returns non-zero for invalid option without backtrace' do
    stdout, stderr, status = run_cli('--bogus')

    expect(status.exitstatus).to eq(1)
    expect(stdout).to eq('')
    expect(stderr).to include('Error:')
    expect(stderr).to include('Usage: xmind_to_json [options] FILE')
    expect(stderr).not_to include(':in `')
  end

  it 'returns non-zero for extra positional args' do
    path = create_zen_xmind(File.join(tmpdir, 'extra.xmind'), zen_simple_sheets)

    stdout, stderr, status = run_cli(path, 'unexpected')

    expect(status.exitstatus).to eq(1)
    expect(stdout).to eq('')
    expect(stderr).to include('Error: unexpected arguments: unexpected')
    expect(stderr).to include('Usage: xmind_to_json [options] FILE')
  end
end
