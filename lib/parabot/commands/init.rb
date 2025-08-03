# frozen_string_literal: true

require "fileutils"
require "yaml"
require_relative "../yaml_text_assembler"
require_relative "../language_inference"
require_relative "../logging_setup"

module Parabot
  module Commands
    class Init < Base
      desc "Initialize a new Parabot project with default configuration"

      option :force, type: :boolean, default: false, desc: "Overwrite existing .parabot.yml file"

      def call(**options)
        init(**options)

        # Setup logging using the same configuration as normal operation, with defaults
        LoggingSetup.setup_default

        initialize_project_config
        initialize_system_prompt
      end

      private

      def initialize_project_config
        target_file = Parabot::System.determine_system_path(".parabot.yml", options[:project_root])

        target_dir = File.dirname(target_file)
        unless Dir.exist?(target_dir)
          logger.error("Target directory doesnt exist: #{target_dir}")
          raise Parabot::Error, "Target directory for configuration does not exist"
        end

        # Check if target already exists
        if File.exist?(target_file) && !options[:force]
          logger.error("Configuration file #{target_file} already exists")
          logger.info("Use --force to overwrite existing configuration")
          raise Parabot::Error, "Configuration file already exists"
        end

        # Detect languages for this project
        languages = detect_language
        supported, unsupported = YamlTextAssembler.partition_language_support(languages)

        # Provide user feedback about language support
        if unsupported.any?
          logger.info("Detected languages: #{languages.join(', ')}")
          logger.info("Full support: #{supported.join(', ')}") if supported.any?
          logger.info("Minimal support: #{unsupported.join(', ')}") if unsupported.any?
        elsif supported.any?
          logger.info("All detected languages have full support: #{supported.join(', ')}")
        end

        dry_run_log "Would create targeted configuration for languages: #{languages.join(', ')}"
        dry_run_log "Target file: #{target_file}"
        return if dry_run?

        begin
          # Assemble targeted configuration as clean YAML text
          yaml_content = YamlTextAssembler.assemble_for_languages(languages)

          # Add header comment to generated file
          config_with_header = build_config_header(languages, supported, unsupported) + yaml_content

          File.write(target_file, config_with_header)

          # Provide success feedback
          action = File.exist?(target_file) && options[:force] ? "Overwrote" : "Created"
          logger.info("#{action} #{target_file} with configuration for: #{languages.join(', ')}")

          logger.info("Languages with minimal support: #{unsupported.join(', ')}") if unsupported.any?
        rescue SystemCallError => e
          logger.error("Failed to initialize configuration: #{e.message}")
          raise e
        end
      end

      def initialize_system_prompt
        target_file = Parabot::System.determine_system_path(".parabot.md", options[:project_root])

        target_dir = File.dirname(target_file)
        unless Dir.exist?(target_dir)
          logger.error("Target directory doesnt exist: #{target_dir}")
          raise Parabot::Error, "Target directory for system prompt does not exist"
        end

        # Check if target already exists
        if File.exist?(target_file) && !options[:force]
          logger.error("System prompt file #{target_file} already exists")
          logger.info("Use --force to overwrite existing file")
          raise Parabot::Error, "System prompt file already exists"
        end

        languages = detect_language
        dry_run_log "Detected languages: #{languages.join(', ')}"
        dry_run_log "Would write system prompt to #{target_file}"

        # Get system prompt directly from source files, not from config that doesn't exist yet
        prompt = build_system_prompt_for_languages(languages)
        dry_run_log "System prompt:"
        dry_run_log prompt

        return if dry_run?

        begin
          File.write(target_file, prompt)

          # Provide success feedback
          action = File.exist?(target_file) && options[:force] ? "Overwrote" : "Created"
          logger.info("#{action} #{target_file} with system prompt for #{languages.join(', ')}")

        rescue SystemCallError => e
          logger.error("Failed to initialize system prompt: #{e.message}")
          raise e
        end
      end

      def build_config_header(languages, supported, unsupported)
        header = "# Generated configuration for: #{languages.join(', ')}\n"
        header += "# \n"

        if unsupported.any?
          header += "# ⚠️  Languages with minimal support: #{unsupported.join(', ')}\n"
          header += "# These languages use basic TDD guidance only.\n"
          header += "# Consider contributing full language support at:\n"
          header += "# https://github.com/AlexParamonov/parabot#contributing-language-support\n"
          header += "#\n"
        end

        header += "# This file was generated by: parabot init\n"
        header += "# Detected languages: #{languages.join(', ')}\n"
        header += "# Full support: #{supported.join(', ')}\n" if supported.any?
        header += "# Minimal support: #{unsupported.join(', ')}\n" if unsupported.any?
        header += "\n"

        header
      end

      def detect_language
        if options[:language].any?
          options[:language]
        else
          # Delegate to LanguageDetector with all languages loaded
          LanguageDetector.detect_with_all_languages(options[:project_root] || ".")
        end
      end

      def build_system_prompt_for_languages(languages)
        # Read base system prompt
        config_dir = File.join(__dir__, "../../../config")
        base_content = File.read(File.join(config_dir, "core_prompts/system_prompt.yml"))
        parsed = YAML.load(base_content)
        base_prompt = parsed["system_prompt"]

        # Add language-specific prompts
        languages.map(&:to_s).each do |lang|
          lang_file = File.join(config_dir, "languages/#{lang}.yml")
          next unless File.exist?(lang_file)

          lang_config = YAML.load_file(lang_file)
          base_prompt += "\n\n#{lang_config['system_prompt']}" if lang_config["system_prompt"]
        end

        base_prompt
      end
    end
  end
end
