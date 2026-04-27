# frozen_string_literal: true

RSpec.describe 'xmind_to_json.gemspec' do
  subject(:specification) do
    Gem::Specification.load(File.expand_path('../xmind_to_json.gemspec', __dir__))
  end

  it 'packages only release-facing files' do
    files = specification.files

    expect(files).to include(
      'lib/xmind_to_json.rb',
      'lib/xmind_to_json/version.rb',
      'lib/xmind_to_json/errors.rb',
      'lib/xmind_to_json/package_reader.rb',
      'lib/xmind_to_json/zen_parser.rb',
      'lib/xmind_to_json/legacy_parser.rb',
      'lib/xmind_to_json/cli.rb',
      'exe/xmind_to_json',
      'exe/xmind2json',
      'README.md',
      'README_CN.md',
      'LICENSE'
    )

    expect(files).not_to include('.DS_Store')
    expect(files).not_to include('Gemfile.lock')
    expect(files).not_to include(a_string_matching(%r{\A(?:spec|docs/superpowers|\.github)/}))
    expect(files).not_to include(a_string_matching(/\.gem\z/))
  end
end
