# frozen_string_literal: true

require "dry/cli"
require_relative "../messaging/adapter_factory"
require_relative "../dry_run_logging"

module Parabot
  module Commands
    class Base < Dry::CLI::Command
      include DryRunLogging

      # Global options available to all commands
      option :config, aliases: ["c"], type: :string, desc: "Path to configuration file"
      option :language, aliases: ["l"], type: :string, desc: "Force language detection (elixir, ruby, etc.)"
      option :dry_run, type: :boolean, default: false, desc: "Show what would be done without executing"
      option :timeout, aliases: ["t"], type: :integer, default: 30, desc: "Timeout in seconds"
      option :project_root, aliases: ["p"], type: :string, default: ".",
                            desc: "Project root directory for configuration and file detection"

      protected

      def config
        @config ||= Configuration.current
      end

      def logger
        require "semantic_logger"
        SemanticLogger[self.class.name]
      end

      def handle_dry_run(message)
        return false unless dry_run?

        dry_run_log(message)
        show_dry_run_details if respond_to?(:show_dry_run_details, true)
        true
      end

      def dry_run?
        options[:dry_run]
      end

      def init(**options)
        @options = options
        @options[:project_root] ||= "."  # Set default when not provided
        @options[:language] = parse_language_option(@options[:language])

        validate_git_repository
      end

      def validate_git_repository
        return if git_repository?

        warning_message = "Warning: Not running in a git repository. Some features may be limited."
        dry_run_log(warning_message)
        logger.warn(warning_message)
      end

      private

      def options
        @options ||= {}
      end

      def git_repository?
        project_root = @options[:project_root] || "."
        system("git -C #{project_root.shellescape} rev-parse --is-inside-work-tree > /dev/null 2>&1")
      end

      def parse_language_option(language_option)
        language_option.to_s.split(",").map(&:strip).map(&:to_sym)
      end

      def language_detector
        @language_detector ||= LanguageDetector.new(config)
      end

      def test_runner
        @test_runner ||= TestRunner.new(messaging_adapter, language_detector, dry_run: dry_run?, config: config,
                                                                              language: options[:language])
      end

      def messaging_adapter
        @messaging_adapter ||= Messaging::AdapterFactory.create(config.messaging_adapter, dry_run: dry_run?)
      end

      def handle_unexpected_error(error)
        logger.error("Unexpected error: #{error.message}")
        logger.debug(error.backtrace.join("\n"))
      end

      def format_message(message)
        <<~MESSAGE
          Mandatory: Refer to @#{Parabot::System.determine_system_path('.parabot.md', @options[:project_root])} for complete instructions and test analysis. Read it unless you have it in your context already.
          #{message}
        MESSAGE
      end

      def send_message(message)
        message = format_message(message)
        logger.info("Sending message to Claude...")
        dry_run_log "Would send message: #{message}"

        messaging_adapter.send_message(message)
      end
    end
  end
end
