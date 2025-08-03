# frozen_string_literal: true

require "yaml"
require "logger"
require_relative "system"

module Parabot
  class YamlTextAssembler
    def self.assemble_for_languages(detected_languages)
      supported, unsupported = partition_language_support(detected_languages)
      warn_about_unsupported_languages(unsupported) if unsupported.any?

      # Convert symbols to strings for consistent processing
      detected_strings = detected_languages.map(&:to_s)

      # Build YAML as text directly to preserve formatting
      build_yaml_text(detected_strings, supported, unsupported)
    end

    def self.supported_languages
      @supported_languages ||= Dir.glob(System.determine_config_path("languages/*.yml"))
                                  .map { |file| File.basename(file, ".yml") }
                                  .sort
    end

    def self.partition_language_support(languages)
      string_languages = languages.map(&:to_s)
      supported = string_languages.select { |lang| supported_languages.include?(lang) }
      unsupported = string_languages - supported
      [supported, unsupported]
    end

    def self.warn_about_unsupported_languages(unsupported)
      unsupported.each do |lang|
        logger.warn("#{lang.capitalize} has minimal support - using basic TDD guidance")
      end
    end

    def self.logger
      @logger ||= Logger.new($stderr).tap { |l| l.level = Logger::WARN }
    end

    def self.read_config_file(path)
      File.read(System.determine_config_path(path))
    end

    def self.indent_lines(content, spaces = 2)
      prefix = " " * spaces
      content.lines.map { |line| line.empty? ? line : "#{prefix}#{line}" }.join
    end

    def self.build_yaml_block(key, content, style = "|")
      "#{key}: #{style}\n" + indent_lines(content).chomp
    end

    def self.build_yaml_text(_detected_languages, supported, unsupported)
      sections = []

      # Add YAML document start
      sections << "---"

      # Add base configuration
      sections << read_config_file("base.yml")
      sections << read_config_file("commands.yml")
      sections << read_config_file("core_prompts/test_guidance.yml")
      sections << read_config_file("core_prompts/system_prompt.yml")

      # Add languages section
      sections << build_languages_section(supported, unsupported)

      sections.join("\n\n")
    end

    def self.build_languages_section(supported, unsupported)
      result = "languages:"

      supported.each { |lang| result += build_supported_language(lang) }
      unsupported.each { |lang| result += build_unsupported_language(lang) }

      result
    end

    def self.build_supported_language(lang)
      lang_file = System.determine_config_path("languages/#{lang}.yml")
      return "" unless File.exist?(lang_file)

      lang_content = File.read(lang_file).strip
      "\n  #{lang}:\n" + indent_lines(lang_content, 4).rstrip
    end

    def self.build_unsupported_language(lang)
      result = "\n  #{lang}:"
      result += build_language_config_arrays(lang)
      result += build_minimal_prompt_block(lang)
      result
    end

    def self.build_language_config_arrays(lang)
      config = ""
      config += "\n    file_extensions:"
      LanguageInference.infer_extensions(lang).each { |ext| config += "\n    - \"#{ext}\"" }
      config += "\n    test_dir:"
      LanguageInference.infer_test_dirs(lang).each { |dir| config += "\n    - #{dir}" }
      config += "\n    project_files:"
      LanguageInference.infer_project_files(lang).each { |file| config += "\n    - #{file}" }
      config
    end

    def self.build_minimal_prompt_block(lang)
      minimal_prompt = build_minimal_system_prompt(lang)
      "\n    system_prompt: |-\n" + indent_lines(minimal_prompt, 6).rstrip
    end

    def self.build_minimal_system_prompt(lang)
      <<~PROMPT
        #{lang.upcase} TDD PATTERNS (MINIMAL SUPPORT):
        - Follow test-first development: write failing test, make it pass, refactor
        - Use descriptive test names that explain the behavior being tested
        - Keep tests isolated and independent of each other
        - Test both success and failure cases
        - Mock external dependencies to ensure test reliability

        #{lang.upcase} BASIC ANTI-PATTERNS TO AVOID:
        - NEVER replace specific assertions with generic "does not raise/throw" checks
        - NEVER convert detailed expectations to simple execution validation
        - NEVER gut tests by removing behavior validation to make them pass
        - ALWAYS fix root causes (configuration, mocking, environment) not symptoms
        - ALWAYS understand what your test assertions are validating before changing them

        DEBUGGING STEPS FOR #{lang.upcase}:
        - Check project dependencies and build configuration
        - Verify test framework setup and imports
        - Use language-specific debugging tools and logging
        - Ensure proper test isolation and cleanup
        - Check for missing mocks or test data setup

        ⚠️  MINIMAL LANGUAGE SUPPORT:
        This is basic TDD guidance for #{lang}. For comprehensive patterns, debugging tips,
        and language-specific best practices, consider contributing full #{lang} support:
        https://github.com/AlexParamonov/parabot#contributing-language-support

        Current minimal support includes:
        - Generic TDD workflow guidance
        - Basic anti-pattern prevention
        - Universal debugging approaches

        Missing advanced support:
        - #{lang}-specific testing frameworks and patterns
        - Language-specific debugging techniques
        - Framework-specific best practices
        - Advanced #{lang} TDD patterns
      PROMPT
    end
  end
end
