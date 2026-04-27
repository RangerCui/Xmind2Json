# frozen_string_literal: true

require 'optparse'
require 'xmind_to_json'

module XmindToJson
  class CLI
    class << self
      def start(argv, stdout: $stdout, stderr: $stderr)
        new(argv, stdout, stderr).start
      end
    end

    def initialize(argv, stdout, stderr)
      @argv = argv.dup
      @stdout = stdout
      @stderr = stderr
      @compact = false
      @version_requested = false
      @help_requested = false
    end

    def start
      option_parser.parse!(argv)
      return print_version if version_requested?
      return print_help if help_requested?

      path = argv.shift
      unless path
        stderr.puts(option_parser)
        return 1
      end
      return unexpected_arguments_error if argv.any?

      stdout.puts(XmindToJson.parse(path, pretty: !compact))
      0
    rescue OptionParser::ParseError => e
      print_error_with_usage(e.message)
      1
    rescue XmindToJson::Error, ArgumentError => e
      stderr.puts("Error: #{e.message}")
      1
    end

    private

    attr_reader :argv, :stdout, :stderr, :compact

    def option_parser
      @option_parser ||= OptionParser.new do |opts|
        opts.banner = 'Usage: xmind_to_json [options] FILE'
        opts.on('--compact', 'Print compact JSON') { @compact = true }
        opts.on('--version', 'Print version') { @version_requested = true }
        opts.on('-h', '--help', 'Print help') { @help_requested = true }
      end
    end

    def version_requested?
      @version_requested == true
    end

    def help_requested?
      @help_requested == true
    end

    def print_version
      stdout.puts(XmindToJson::VERSION)
      0
    end

    def print_help
      stdout.puts(option_parser)
      0
    end

    def unexpected_arguments_error
      print_error_with_usage("unexpected arguments: #{argv.join(' ')}")
      1
    end

    def print_error_with_usage(message)
      stderr.puts("Error: #{message}")
      stderr.puts(option_parser)
    end
  end
end
