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
    files = `git ls-files -z`.split("\x0")
    if files.empty?
      patterns = [
        'lib/**/*',
        'exe/*',
        'README*',
        'LICENSE*',
        'Gemfile',
        'Rakefile',
        'xmind_to_json.gemspec'
      ]
      files = patterns.flat_map { |pattern| Dir.glob(pattern) }
      files = files.select { |path| File.file?(path) }
      files.uniq!
    end

    files.reject do |f|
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
