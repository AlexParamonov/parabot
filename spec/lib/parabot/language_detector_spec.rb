# frozen_string_literal: true

RSpec.describe Parabot::LanguageDetector do
  include TestHelpers

  let(:all_languages_config) do
    <<~YAML
      languages:
        elixir:
          file_extensions: [".ex", ".exs"]
          project_files: ["mix.exs", "mix.lock", ".formatter.exs"]
        javascript:
          file_extensions: [".js", ".jsx", ".mjs"]
          project_files: ["package.json"]
        kotlin:
          file_extensions: [".kt", ".kts"]
          project_files: ["build.gradle.kts", "build.gradle", "pom.xml"]
        ruby:
          file_extensions: [".rb", ".rake"]
          project_files: ["Gemfile", "Rakefile", ".ruby-version", "Gemfile.lock"]#{' '}
        shell:
          file_extensions: [".sh", ".bash", ".bats"]
          project_files: []
        typescript:
          file_extensions: [".ts", ".tsx"]
          project_files: ["tsconfig.json"]
    YAML
  end

  let(:detector) { described_class.new }

  describe ".detect_with_all_languages" do
    it "detects languages without requiring manual config setup" do
      with_thread_safe_test_environment do |temp_dir|
        # Create a simple Ruby project
        create_git_file_at_path(temp_dir, "Gemfile")
        create_git_file_at_path(temp_dir, "lib/app.rb")

        result = described_class.detect_with_all_languages(temp_dir)
        expect(result).to eq([:ruby])
      end
    end

    it "detects multiple languages in multi-language projects" do
      with_thread_safe_test_environment do |temp_dir|
        # Create multi-language project with project files
        create_git_file_at_path(temp_dir, "Gemfile")      # ruby
        create_git_file_at_path(temp_dir, "mix.exs")      # elixir
        create_git_file_at_path(temp_dir, "package.json") # javascript

        result = described_class.detect_with_all_languages(temp_dir)
        expect(result).to contain_exactly(:elixir, :javascript, :ruby)
      end
    end

    it "returns [:unknown] for empty directories" do
      with_thread_safe_test_environment do |temp_dir|
        result = described_class.detect_with_all_languages(temp_dir)
        expect(result).to eq([:unknown])
      end
    end
  end

  describe "#detect_all_languages" do
    describe "core detection" do
      it "detects languages from project files and extensions" do
        with_thread_safe_test_environment do |temp_dir|
          config = create_and_load_config(temp_dir, all_languages_config)

          # Project files
          create_git_file_at_path(temp_dir, "Gemfile")
          create_git_file_at_path(temp_dir, "mix.exs")
          create_git_file_at_path(temp_dir, "tsconfig.json")

          detector = described_class.new(config)
          result = detector.detect_all_languages(temp_dir)
          expect(result).to contain_exactly(:elixir, :ruby, :typescript)

          # Add missing project files for realistic multi-language project
          create_git_file_at_path(temp_dir, "package.json")      # javascript
          create_git_file_at_path(temp_dir, "build.gradle.kts")  # kotlin

          # Extension files
          create_git_file_at_path(temp_dir, "app.rb")
          create_git_file_at_path(temp_dir, "script.js")
          create_git_file_at_path(temp_dir, "lib/app.ex")
          create_git_file_at_path(temp_dir, "src/App.kt")
          create_git_file_at_path(temp_dir, "deploy.sh")
          create_git_file_at_path(temp_dir, "scripts/build.sh")  # second shell file
          create_git_file_at_path(temp_dir, "src/types.ts")

          result = detector.detect_all_languages(temp_dir)
          expect(result).to contain_exactly(:elixir, :javascript, :kotlin, :ruby, :shell, :typescript)
        end
      end

      it "detects languages from nested directories" do
        with_thread_safe_test_environment do |temp_dir|
          config = create_and_load_config(temp_dir, all_languages_config)

          create_git_file_at_path(temp_dir, "src/main/kotlin/deep/nested/App.kt")
          create_git_file_at_path(temp_dir, "lib/very/deep/nested/app.rb")
          create_git_file_at_path(temp_dir, "build.gradle.kts")  # kotlin project file
          create_git_file_at_path(temp_dir, "Gemfile")           # ruby project file

          detector = described_class.new(config)
          result = detector.detect_all_languages(temp_dir)
          expect(result).to contain_exactly(:kotlin, :ruby)
        end
      end
    end

    describe "git integration" do
      it "detects from both tracked and untracked files" do
        with_thread_safe_test_environment do |temp_dir|
          config = create_and_load_config(temp_dir, all_languages_config)

          create_git_file_at_path(temp_dir, "tracked.rb")
          create_git_file_at_path(temp_dir, "tracked2.rb") # need 2+ for significance
          create_untracked_file_at_path(temp_dir, "untracked.js")
          create_untracked_file_at_path(temp_dir, "untracked2.js") # need 2+ for significance

          detector = described_class.new(config)
          result = detector.detect_all_languages(temp_dir)
          expect(result).to contain_exactly(:javascript, :ruby)
        end
      end

      it "respects .gitignore patterns" do
        with_thread_safe_test_environment do |temp_dir|
          config = create_and_load_config(temp_dir, all_languages_config)

          create_gitignore_at_path(temp_dir, ["*.log", "node_modules/", "build/", "ignored.rb"])

          # Ignored files (should not be detected)
          create_file_at_path(temp_dir, "debug.log")
          create_file_at_path(temp_dir, "ignored.rb")
          create_file_at_path(temp_dir, "node_modules/pkg/index.js")
          create_file_at_path(temp_dir, "build/dist/app.rb")

          # Non-ignored files (should be detected) - need 2+ or project file
          create_git_file_at_path(temp_dir, "src/main.js")
          create_git_file_at_path(temp_dir, "src/app.js") # second js file for significance

          detector = described_class.new(config)
          result = detector.detect_all_languages(temp_dir)
          expect(result).to contain_exactly(:javascript)
        end
      end

      it "handles mixed staged and untracked files" do
        with_thread_safe_test_environment do |temp_dir|
          config = create_and_load_config(temp_dir, all_languages_config)

          # Staged files
          create_git_file_at_path(temp_dir, "mix.exs") # elixir project file
          create_git_file_at_path(temp_dir, "lib/app.ex")

          # Untracked but not ignored
          create_untracked_file_at_path(temp_dir, "tsconfig.json") # typescript project file
          create_untracked_file_at_path(temp_dir, "src/app.ts")

          detector = described_class.new(config)
          result = detector.detect_all_languages(temp_dir)
          expect(result).to contain_exactly(:elixir, :typescript)
        end
      end
    end

    describe "edge cases" do
      it "returns [:unknown] for empty repository" do
        with_thread_safe_test_environment do |temp_dir|
          result = detector.detect_all_languages(temp_dir)
          expect(result).to eq([:unknown])
        end
      end

      it "returns [:unknown] for non-existent path" do
        result = detector.detect_all_languages("/tmp/non_existent_#{Time.now.to_i}")
        expect(result).to eq([:unknown])
      end

      it "handles empty files correctly" do
        with_thread_safe_test_environment do |temp_dir|
          config = create_and_load_config(temp_dir, all_languages_config)

          create_git_file_at_path(temp_dir, "empty.rb", "")
          create_git_file_at_path(temp_dir, "empty2.rb", "")  # need 2+ for significance
          create_git_file_at_path(temp_dir, "empty.js", "")
          create_git_file_at_path(temp_dir, "empty2.js", "")  # need 2+ for significance

          detector = described_class.new(config)
          result = detector.detect_all_languages(temp_dir)
          expect(result).to contain_exactly(:javascript, :ruby)
        end
      end

      it "ignores files without recognizable extensions" do
        with_thread_safe_test_environment do |temp_dir|
          config = create_and_load_config(temp_dir, all_languages_config)

          create_git_file_at_path(temp_dir, "README")
          create_git_file_at_path(temp_dir, "LICENSE")
          create_git_file_at_path(temp_dir, "Makefile")
          create_git_file_at_path(temp_dir, "Gemfile")  # ruby project file for definitive detection
          create_git_file_at_path(temp_dir, "valid.rb")

          detector = described_class.new(config)
          result = detector.detect_all_languages(temp_dir)
          expect(result).to eq([:ruby])
        end
      end

      it "handles deeply nested files" do
        with_thread_safe_test_environment do |temp_dir|
          config = create_and_load_config(temp_dir, all_languages_config)

          deep_path = "a/b/c/d/e/f/g/h/i/j/k/l/m/n/o/p"
          create_git_file_at_path(temp_dir, "#{deep_path}/deep.rb")
          create_git_file_at_path(temp_dir, "Gemfile")  # ruby project file for definitive detection

          detector = described_class.new(config)
          result = detector.detect_all_languages(temp_dir)
          expect(result).to eq([:ruby])
        end
      end

      it "handles special characters in filenames" do
        with_thread_safe_test_environment do |temp_dir|
          config = create_and_load_config(temp_dir, all_languages_config)

          # Add project files for definitive detection
          create_git_file_at_path(temp_dir, "Gemfile")        # ruby
          create_git_file_at_path(temp_dir, "package.json")   # javascript
          create_git_file_at_path(temp_dir, "tsconfig.json")  # typescript

          create_git_file_at_path(temp_dir, "app-test.rb")
          create_git_file_at_path(temp_dir, "my_file.js")
          create_git_file_at_path(temp_dir, "Component.tsx")

          detector = described_class.new(config)
          result = detector.detect_all_languages(temp_dir)
          expect(result).to contain_exactly(:javascript, :ruby, :typescript)
        end
      end
    end

    describe "result format" do
      it "always returns array of symbols" do
        with_thread_safe_test_environment do |temp_dir|
          config = create_and_load_config(temp_dir, all_languages_config)

          create_git_file_at_path(temp_dir, "Gemfile") # ruby project file for definitive detection
          create_git_file_at_path(temp_dir, "app.rb")

          detector = described_class.new(config)
          result = detector.detect_all_languages(temp_dir)
          expect(result).to be_an(Array)
          expect(result.all? { |lang| lang.is_a?(Symbol) }).to be true
        end
      end

      it "returns sorted results consistently" do
        with_thread_safe_test_environment do |temp_dir|
          config = create_and_load_config(temp_dir, all_languages_config)

          # Create files in random order - need 2+ of each for significance OR project files
          create_git_file_at_path(temp_dir, "z.sh")
          create_git_file_at_path(temp_dir, "deploy.sh")  # second shell file
          create_git_file_at_path(temp_dir, "a.rb")
          create_git_file_at_path(temp_dir, "b.rb")       # second ruby file
          create_git_file_at_path(temp_dir, "m.js")
          create_git_file_at_path(temp_dir, "n.js")       # second js file
          create_git_file_at_path(temp_dir, "b.ex")
          create_git_file_at_path(temp_dir, "c.ex")       # second elixir file

          detector = described_class.new(config)
          result = detector.detect_all_languages(temp_dir)
          expect(result).to eq(%i[elixir javascript ruby shell])
        end
      end
    end
  end
end
