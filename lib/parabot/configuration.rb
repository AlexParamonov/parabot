# frozen_string_literal: true

require "config"
require "pathname"
require "yaml"

require_relative "errors"
require_relative "language_detector"
require_relative "system"

module Parabot
  class Configuration
    class << self
      def load(file = nil, project_root = nil)
        @instance ||= new(project_root).tap { |config| config.load_config(file) }
      end

      def current
        @instance || load
      end

      def reset!
        @instance = nil
      end
    end

    attr_reader :config, :project_root

    def initialize(project_root = nil)
      @project_root = project_root || Dir.pwd
      setup_config
    end

    def load_config(file = nil)
      files = file ? resolve_config_file_path(file)
                   : config_files

      Config.load_and_set_settings(*files)

      @config = Settings
    rescue StandardError => e
      raise ConfigurationError, "Failed to load configuration: #{e.message}"
    end

    # Configuration accessors
    def log_level
      config.log_level&.to_sym || :warn
    end

    def log_file
      config.log_file || "stderr"
    end

    def test_command(language)
      # Get test command from language-specific configuration
      lang_config = config.languages&.public_send(language.to_sym)
      lang_config&.test_command
    end

    def custom_commands
      config.commands&.to_h || {}
    end

    def language
      config.language || "auto"
    end

    def all_language_extensions
      return {} unless config.languages

      @all_language_extensions ||=
        config.languages.map do |lang, lang_config|
          extensions = lang_config&.file_extensions&.to_a || []
          [lang, extensions] unless extensions.empty?
        end.compact.to_h
    end

    def all_language_project_files
      return {} unless config.languages

      result = {}
      config.languages.each do |lang, lang_config|
        project_files = lang_config&.project_files&.to_a || []
        result[lang] = project_files unless project_files.empty?
      end
      result
    rescue StandardError
      {}
    end

    # Always returns: base_prompt + language_specific_addition
    def system_prompt(detected_languages = [])
      base_prompt = config.system_prompt || ""
      languages = Array(detected_languages)

      language_addition =
        languages.map do |lang|
          language_specific_system_prompt(lang)
        end.reject(&:empty?).join("\n")

      base_prompt + maybe_multi_language_notice(languages) + language_addition
    end

    def test_analysis_prompt
      test_guidance = config.test_guidance

      template = <<~TEMPLATE
        Analyze TEST RESULTS:
        <test_results_file>
        {{results}}
        </test_results_file>

        #{test_guidance}
      TEMPLATE

      template.strip
    end

    def test_guidance(language)
      config.languages&.public_send(language.to_s)&.test_guidance
    end

    def messaging_adapter
      config.adapter&.to_sym || :tmux
    end

    private

    def resolve_config_file_path(file)
      Parabot::System.determine_path(file, project_root).tap do |resolved_file|
        logger.warn("file #{resolved_file} not found") unless File.exist?(resolved_file)
      end
    end

    def setup_config
      Config.setup do |config|
        config.const_name = "Settings"
        config.use_env = true
        config.env_prefix = "PARABOT"
        config.env_separator = "_"
      end
    end

    def config_files
      [
        Pathname.new(Dir.home) / ".parabot.yml",
        Pathname.new(Dir.home) / ".config" / "parabot" / ".parabot.yml",
        Parabot::System.determine_system_path(".parabot.yml", project_root)
      ].map do |path|
        path.to_s if File.exist?(path)
      end.compact
    end

    def resolve_log_file_path
      path = Pathname.new(log_file)
      return path.to_s if path.absolute?

      (Pathname.new(project_root) / path).to_s
    end

    def ensure_log_directory(file_path)
      dir = File.dirname(file_path)
      return if Dir.exist?(dir)

      require "fileutils"
      FileUtils.mkdir_p(dir)
    rescue SystemCallError => e
      raise ConfigurationError, "Cannot create log directory #{dir}: #{e.message}"
    end

    def logger
      require "semantic_logger"
      SemanticLogger[self.class.name]
    end

    # Multi-language prompt support methods
    def language_specific_system_prompt(language)
      return "" unless language.is_a?(Symbol)

      lang_config = config.languages&.public_send(language.to_s)
      return "" unless lang_config&.system_prompt

      "\n\n#{lang_config.system_prompt}"
    end

    def language_specific_test_guidance(language)
      return "" unless language.is_a?(Symbol)

      lang_config = config.languages&.public_send(language.to_s)
      lang_config&.test_guidance || ""
    end

    def maybe_multi_language_notice(languages)
      return "" if Array(languages).size < 2

      "\n\nMULTI-LANGUAGE PROJECT: #{languages.join(', ')}\nApply appropriate language conventions for each.\n"
    end
  end
end
