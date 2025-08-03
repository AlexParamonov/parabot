# frozen_string_literal: true

require "pathname"
require "set"
require "shellwords"
require "yaml"

module Parabot
  class LanguageDetector
    def initialize(config = Configuration.current)
      @config = config
      @project_root = config.project_root
    end

    # Class method for detecting languages with all available language configs loaded
    # Used by init command and other contexts that need complete language detection
    def self.detect_with_all_languages(project_root = Dir.pwd)
      config = create_full_language_config(project_root)
      detector = new(config)
      detector.detect_all_languages(project_root)
    end

    private_class_method def self.create_full_language_config(project_root)
      # Load all available language configs
      config_dir = File.join(__dir__, "../../config")
      languages = {}

      Dir.glob(File.join(config_dir, "languages/*.yml")).each do |lang_file|
        lang_name = File.basename(lang_file, ".yml")
        languages[lang_name] = YAML.load_file(lang_file)
      end

      # Create a minimal config object that supports language detection
      Class.new do
        def initialize(languages, project_root)
          @languages = languages
          @project_root = project_root
        end

        attr_reader :project_root

        def all_language_extensions
          @languages.transform_values { |lang_config| lang_config["file_extensions"] }
        end

        def all_language_project_files
          result = {}
          @languages.each do |lang, lang_config|
            project_files = lang_config["project_files"] || []
            result[lang] = project_files unless project_files.empty?
          end
          result
        end

        def detect_language_from_extensions(extensions)
          all_language_extensions.each do |lang, lang_extensions|
            next if lang_extensions.nil?
            return lang if (lang_extensions & extensions).any?
          end
          nil
        end
      end.new(languages, project_root)
    end

    def detect_all_languages(path = project_root)
      detected_languages = Set.new

      # 1. Check for definitive project files first (always included)
      detected_languages.merge(detect_from_project_files(path))

      # 2. Get extensions with counts, filter by threshold to avoid fixture noise
      detected_languages.merge(detect_from_extensions_with_threshold(path))

      # 3. Return sorted array or [:unknown] if empty
      detected_languages.empty? ? [:unknown] : detected_languages.to_a.sort
    end

    # Find language from file extensions
    def find_language_from_extensions(extensions)
      return nil if extensions.empty?

      config.all_language_extensions.each do |lang, lang_extensions|
        next if lang_extensions.empty?
        return lang.to_s if (lang_extensions & extensions).any?
      end

      nil
    end

    private

    attr_reader :config, :project_root

    def detect_from_project_files(path)
      return [] unless config.all_language_project_files
      return [] unless File.directory?(path.to_s)

      escaped_path = Shellwords.escape(path.to_s)
      all_files = `git -C #{escaped_path} ls-files --cached --others --exclude-standard 2>/dev/null`.split("\n")

      detected = []
      config.all_language_project_files.each do |lang, project_files|
        project_files.each do |project_file|
          if all_files.include?(project_file)
            detected << lang.to_sym
            break # Found this language, move to next
          end
        end
      end

      detected
    rescue StandardError
      []
    end

    def detect_from_extensions_with_threshold(path)
      extension_counts = get_extension_counts(path)
      return [] if extension_counts.empty?

      # Only extensions with 2+ files (duplicates) indicate significant codebases
      # This automatically filters out single fixture files
      significant_extensions = extension_counts.keys

      # Map extensions to languages using our own method
      significant_extensions.filter_map do |ext|
        lang = find_language_from_extensions([ext])
        lang&.to_sym
      end

    rescue StandardError
      []
    end

    def get_extension_counts(path)
      return {} unless File.directory?(path.to_s)

      escaped_path = Shellwords.escape(path.to_s)
      # Get extensions with 2+ occurrences (avoid single fixture files)
      output = `git -C #{escaped_path} ls-files --cached --others --exclude-standard | rev | cut -d . -f1 | rev | sort | uniq -cd | sort -gr | head -10 2>/dev/null`

      # Parse "count extension" format from uniq -cd output
      counts = {}
      output.split("\n").each do |line|
        parts = line.strip.split
        next unless parts.size == 2

        count, ext = parts[0].to_i, parts[1]
        next if ext.empty? || count <= 0

        counts[".#{ext}"] = count
      end

      counts
    rescue StandardError
      {}
    end
  end
end
