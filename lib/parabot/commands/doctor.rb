# frozen_string_literal: true

require "dry/cli"
require_relative "../configuration"
require_relative "../cli"

module Parabot
  module Commands
    class Doctor < Dry::CLI::Command
      desc "Diagnose configuration and environment health"

      argument :file, required: false, desc: "Specific config file to validate"
      option :plain, type: :boolean, default: false, desc: "Plain text output for logging or files"
      option :project_root, aliases: ["p"], type: :string, desc: "Project root directory for configuration"

      example [
        "parabot doctor                    # Check default configuration and environment",
        "parabot doctor custom.yml        # Check specific config file",
        "parabot doctor --plain           # Plain text output for logging or files"
      ]

      def call(file: nil, plain: false, project_root: nil, **)
        @plain_output = plain
        log("Running Parabot health check...", :health_check)

        begin
          # Load configuration
          config = Configuration.load(file, project_root)

          log("Configuration loaded successfully", :ok)
          validate_config_schema(config)

          log("Health check completed!", :success)
        rescue ConfigurationError => e
          log("Configuration error: #{e.message}", :error)
          exit 1
        rescue StandardError => e
          log("Unexpected error: #{e.message}", :fatal)
          exit 1
        end
      end

      private

      def validate_config_schema(config)
        header("Schema Validation:")

        # Check recommended sections
        validate_section_presence(config, "languages")
        validate_section_presence(config, "commands")

        # Validate specific sections
        validate_test_commands_schema(config)
        validate_custom_commands_schema(config)
        validate_languages_schema(config)
      end

      def validate_section_presence(config, section_name)
        if config.config.respond_to?(section_name) && config.config.public_send(section_name)
          log("#{section_name} section found", :ok)
        else
          log("Missing recommended section: #{section_name}", :warn)
        end
      end

      def validate_test_commands_schema(config)
        return unless config.config.languages

        header("Test Commands:")
        test_commands = {}

        # Extract test commands from language configurations
        config.config.languages.to_h.each do |lang, lang_config|
          if lang_config&.[]("test_command") || lang_config&.[](:test_command)
            test_command = lang_config["test_command"] || lang_config[:test_command]
            test_commands[lang] = test_command
          end
        end

        if test_commands.empty?
          log("No test commands configured in any language", :warn)
          return
        end

        test_commands.each do |lang, command|
          next unless command.is_a?(String) && !command.empty?

          cmd_name = command.split.first
          if system("which #{cmd_name} > /dev/null 2>&1")
            log("#{lang}: #{command}", :ok)
          else
            log("#{lang}: #{command} (command '#{cmd_name}' not found in PATH)", :error)
          end
        end
      end

      def validate_custom_commands_schema(config)
        return unless config.config.commands

        header("Custom Commands:")
        commands = config.config.commands.to_h

        if commands.empty?
          log("No custom commands configured", :info)
          return
        end

        commands.each do |cmd, value|
          if value.is_a?(String) && !value.empty?
            log("#{cmd}: #{value.length > 50 ? "#{value[0..47]}..." : value}", :ok)
          else
            log("#{cmd}: invalid command definition", :error)
          end
        end
      end

      def validate_languages_schema(config)
        return unless config.config.languages

        header("Languages:")
        languages = config.config.languages

        if languages.to_h.empty?
          log("No language configurations found", :info)
          return
        end

        languages.each do |lang, lang_config|
          next unless lang_config

          status_items = []
          status_items << "system_prompt" if lang_config["system_prompt"] || lang_config[:system_prompt]
          status_items << "test_guidance" if lang_config["test_guidance"] || lang_config[:test_guidance]

          file_extensions = lang_config["file_extensions"] || lang_config[:file_extensions]
          if file_extensions&.any?
            extensions = Array(file_extensions).join(", ")
            status_items << "extensions: #{extensions}"
          end

          if status_items.any?
            log("#{lang}: #{status_items.join(', ')}", :ok)
          else
            log("#{lang}: incomplete configuration", :warn)
          end
        end
      end

      # Doctor-specific output methods
      def log(message, icon = nil)
        formatted = format_with_icon(message, icon)
        Kernel.puts formatted
      end

      def header(message)
        Kernel.puts "" unless plain_output? # Add blank line before header
        log(message, :info)
      end

      def format_with_icon(message, icon)
        return message unless icon

        # Use plain output if explicitly enabled
        if plain_output?
          text_icon = icon_to_text(icon)
          text_icon ? "#{text_icon} #{message}" : message
        else
          emoji_icon = icon_to_emoji(icon)
          emoji_icon ? "#{emoji_icon} #{message}" : message
        end
      end

      def icon_to_emoji(icon)
        case icon
        when :success then "🎉"
        when :error then "❌"
        when :warn then "⚠️"
        when :health_check then "🩺"
        when :fatal then "💥"
        when :ok then "🟢"
        end
      end

      def icon_to_text(icon)
        case icon
        when :health_check then "[HEALTH CHECK]"
        else "[#{icon.to_s.upcase}]"
        end
      end

      def plain_output?
        @plain_output || false
      end
    end
  end
end
