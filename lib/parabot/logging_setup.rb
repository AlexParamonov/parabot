# frozen_string_literal: true

require "semantic_logger"
require "pathname"

module Parabot
  class LoggingSetup
    def self.setup_with_config(config)
      new(config.log_level, config.log_file, config.method(:resolve_log_file_path),
          config.method(:ensure_log_directory)).setup
    end

    def self.setup_default(level = :info, file = "stderr")
      new(level, file).setup
    end

    def initialize(level = :info, file = "stderr", file_resolver = nil, dir_ensurer = nil)
      @level = level
      @file = file
      @file_resolver = file_resolver
      @dir_ensurer = dir_ensurer
    end

    def setup
      SemanticLogger.default_level = @level
      SemanticLogger.clear_appenders!

      if %w[stderr stdout].include?(@file)
        setup_stderr_logging
      else
        setup_file_logging
      end
    rescue StandardError => e
      # Fall back to stderr logging if file logging fails
      fallback_to_stderr(e)
    end

    private

    attr_reader :level, :file, :file_resolver, :dir_ensurer

    def setup_stderr_logging
      SemanticLogger.add_appender(io: $stderr, formatter: custom_formatter)
    end

    def setup_file_logging
      file_path = file_resolver ? file_resolver.call : @file
      dir_ensurer&.call(file_path)
      SemanticLogger.add_appender(file: file_path, formatter: :default)
    end

    def fallback_to_stderr(error)
      SemanticLogger.clear_appenders!
      SemanticLogger.add_appender(io: $stderr, formatter: custom_formatter)
      SemanticLogger["Parabot::LoggingSetup"].warn("Failed to setup file logging: #{error.message}")
    end

    def custom_formatter
      proc do |log|
        reset_color = "\e[0m"
        level_color = case log.level
                      when :trace, :debug then "\e[0;90m"   # GRAY - Dark gray like shell
                      when :info then "\e[0;36m"            # CYAN - Cyan like shell
                      when :warn then "\e[1;33m"            # YELLOW - Bold yellow like shell
                      when :error, :fatal then "\e[0;31m"   # RED - Red like shell
                      else "\e[0m" # Default
                      end
        level_tag = "[#{log.level.to_s.upcase}]"
        "#{level_color}#{level_tag}#{reset_color} #{log.message}"
      end
    end
  end
end
