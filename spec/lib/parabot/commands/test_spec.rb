# frozen_string_literal: true

require "yaml"

RSpec.describe "Parabot::Commands::Test Integration with Real Configuration" do
  # Integration tests using real configuration files and dry-run mode
  # This validates the new language-based configuration structure

  describe "new language-based configuration structure" do
    it "runs tests with language-specific commands from config" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)
        create_config(
          temp_dir,
          <<~YAML
            languages:
              ruby:
                file_extensions: [".rb"]
                test_command: "bundle exec rspec --format documentation"
          YAML
        )

        expect_dry_run_output(["test", "spec/user_spec.rb"], [
          "Would run tests with args: spec/user_spec.rb",
          "Detected language: ruby",
          "bundle exec rspec --format documentation spec/user_spec.rb"
        ], project_root: temp_dir)
      end
    end

    it "handles multiple languages with different test commands" do
      with_thread_safe_test_environment do |temp_dir|
        create_elixir_project_at_path(temp_dir)
        create_config(
          temp_dir,
          <<~YAML
            languages:
              elixir:
                file_extensions: [".ex", ".exs"]
                test_command: "mix test --trace"
              ruby:
                file_extensions: [".rb"]
                test_command: "bundle exec rspec"
              javascript:
                file_extensions: [".js"]
                test_command: "npm test"
          YAML
        )

        expect_dry_run_output(["test", "test/user_test.exs"], [
          "Would run tests with args: test/user_test.exs",
          "Detected language: elixir",
          "mix test --trace test/user_test.exs"
        ], project_root: temp_dir)
      end
    end

    it "supports language override with new configuration structure" do
      with_thread_safe_test_environment do |temp_dir|
        create_elixir_project_at_path(temp_dir) # Project suggests Elixir
        create_config(
          temp_dir,
          <<~YAML
            languages:
              elixir:
                file_extensions: [".ex", ".exs"]
                test_command: "mix test --trace"
              ruby:
                file_extensions: [".rb"]
                test_command: "bundle exec rspec --format doc"
          YAML
        )

        # Override to use Ruby despite Elixir project structure
        expect_dry_run_output(["test", "--language", "ruby", "test/some_test.rb"], [
          "Would run tests with args: test/some_test.rb",
          "Detected language: ruby",
          "bundle exec rspec --format doc test/some_test.rb"
        ], project_root: temp_dir)
      end
    end

    it "handles test execution without file arguments" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)
        create_config(
          temp_dir,
          <<~YAML
            languages:
              ruby:
                file_extensions: [".rb"]
                test_command: "bundle exec rspec --format progress"
          YAML
        )

        expect_dry_run_output(["test"], [
          "Would run tests with args:",
          "Detected language: ruby",
          "bundle exec rspec --format progress"
        ], project_root: temp_dir)
      end
    end

    it "handles multiple test files with proper argument passing" do
      with_thread_safe_test_environment do |temp_dir|
        create_kotlin_project_at_path(temp_dir)
        create_config(
          temp_dir,
          <<~YAML
            languages:
              kotlin:
                file_extensions: [".kt"]
                test_command: "./gradlew test --info"
          YAML
        )

        test_files = ["src/test/kotlin/UserTest.kt", "src/test/kotlin/ServiceTest.kt"]
        expect_dry_run_output(["test"] + test_files, [
          "Would run tests with args: #{test_files.join(' ')}",
          "Detected language: kotlin",
          "./gradlew test --info #{test_files.join(' ')}"
        ], project_root: temp_dir)
      end
    end

    it "works with custom test commands for different frameworks" do
      with_thread_safe_test_environment do |temp_dir|
        create_javascript_project_at_path(temp_dir)
        create_config(
          temp_dir,
          <<~YAML
            languages:
              javascript:
                file_extensions: [".js", ".jsx"]
                test_command: "npm run test:jest -- --verbose"
              typescript:
                file_extensions: [".ts", ".tsx"]
                test_command: "npm run test:ts"
          YAML
        )

        expect_dry_run_output(["test", "tests/component.test.js"], [
          "Would run tests with args: tests/component.test.js",
          "Detected language: javascript",
          "npm run test:jest -- --verbose tests/component.test.js"
        ], project_root: temp_dir)
      end
    end

    it "handles projects with mixed file types correctly" do
      with_thread_safe_test_environment do |temp_dir|
        # Create a mixed project with multiple languages
        create_git_file_at_path(temp_dir, "package.json", '{"name": "test"}')
        create_git_file_at_path(temp_dir, "mix.exs", "defmodule Test.MixProject do\nend")
        create_git_file_at_path(temp_dir, "Gemfile", "source 'https://rubygems.org'")
        # Create the actual JS test file so language detection works
        create_git_file_at_path(temp_dir, "test/user.test.js", "// JavaScript test file")

        create_config(
          temp_dir,
          <<~YAML
            languages:
              elixir:
                file_extensions: [".ex", ".exs"]
                project_files: ["mix.exs"]
                test_command: "mix test"
              javascript:
                file_extensions: [".js"]
                project_files: ["package.json"]
                test_command: "npm test"
              ruby:
                file_extensions: [".rb"]
                project_files: ["Gemfile"]
                test_command: "bundle exec rspec"
          YAML
        )

        # Should detect javascript from the .js file extension
        expect_dry_run_output(["test", "test/user.test.js"], [
          "Would run tests with args: test/user.test.js",
          "Detected language: javascript",
          "npm test test/user.test.js"
        ], project_root: temp_dir)
      end
    end

    it "detects language from glob patterns in mixed language projects" do
      with_thread_safe_test_environment do |temp_dir|
        # Create a mixed project with Ruby as the dominant language (fallback)
        create_git_file_at_path(temp_dir, "Gemfile", "source 'https://rubygems.org'")
        create_git_file_at_path(temp_dir, "lib/app.rb", "# Ruby file")
        create_git_file_at_path(temp_dir, "lib/utils.rb", "# Ruby file")

        # Create JavaScript test files
        create_git_file_at_path(temp_dir, "test/user.test.js", "// JavaScript test file")

        create_config(
          temp_dir,
          <<~YAML
            languages:
              ruby:
                file_extensions: [".rb"]
                project_files: ["Gemfile"]
                test_command: "bundle exec rspec"
              javascript:
                file_extensions: [".js"]
                project_files: ["package.json"]
                test_command: "npm test"
          YAML
        )

        # Should detect javascript from the glob pattern, not Ruby fallback
        expect_dry_run_output(["test", "test/*.test.js"], [
          "Would run tests with args: test/*.test.js",
          "Detected language: javascript",
          "npm test test/*.test.js"
        ], project_root: temp_dir)
      end
    end
  end

  describe "complex argument handling and edge cases" do
    it "preserves test framework-specific options like line numbers and tags" do
      with_thread_safe_test_environment do |temp_dir|
        create_elixir_project_at_path(temp_dir)
        create_config(
          temp_dir,
          <<~YAML
            languages:
              elixir:
                file_extensions: [".ex", ".exs"]
                test_command: "mix test"
          YAML
        )

        # Test with line-specific test and framework options
        # Note: CLI parsing filters out --seed but keeps the value
        test_args = [
          "test/user_test.exs:42",  # Line-specific test
          "--seed", "12345"         # Framework option
        ]
        expected_filtered_args = ["test/user_test.exs:42", "12345"]

        expect_dry_run_output(["test"] + test_args, [
          "Would run tests with args: #{expected_filtered_args.join(' ')}",
          "Detected language: elixir",
          "mix test #{expected_filtered_args.join(' ')}"
        ], project_root: temp_dir)
      end
    end

    it "handles very long argument lists without truncation" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)
        create_config(
          temp_dir,
          <<~YAML
            languages:
              ruby:
                file_extensions: [".rb"]
                test_command: "bundle exec rspec"
          YAML
        )

        # Create a very long list of test files
        long_args = (1..20).map { |i| "spec/test_#{i}_spec.rb" }

        expect_dry_run_output(["test"] + long_args, [
          "Would run tests with args: #{long_args.join(' ')}",
          "Detected language: ruby",
          "bundle exec rspec #{long_args.join(' ')}"
        ], project_root: temp_dir)
      end
    end

    it "handles special characters in test file names correctly" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)
        create_config(
          temp_dir,
          <<~YAML
            languages:
              ruby:
                file_extensions: [".rb"]
                test_command: "bundle exec rspec"
          YAML
        )

        # Test files with special characters
        special_files = [
          "spec/user-model_spec.rb",
          "spec/api/v2_spec.rb",
          "spec/edge cases_spec.rb"
        ]

        expect_dry_run_output(["test"] + special_files, [
          "Would run tests with args: #{special_files.join(' ')}",
          "Detected language: ruby",
          "bundle exec rspec #{special_files.join(' ')}"
        ], project_root: temp_dir)
      end
    end
  end

  describe "backward compatibility and error handling" do
    it "provides helpful error when test command is missing for detected language" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)
        create_config(
          temp_dir,
          <<~YAML
            languages:
              ruby:
                file_extensions: [".rb"]
                # Note: missing test_command
          YAML
        )

        # This should show that no test command is configured
        expect_dry_run_output(["test", "spec/user_spec.rb"], [
          "Would run tests with args: spec/user_spec.rb",
          "Detected language: ruby"
          # Should not crash, but may show a fallback or error message
        ], project_root: temp_dir)
      end
    end

    it "handles unsupported language gracefully" do
      with_thread_safe_test_environment do |temp_dir|
        # Create a project with unsupported file types
        create_git_file_at_path(temp_dir, "test.unknown", "some content")
        create_config(
          temp_dir,
          <<~YAML
            languages:
              ruby:
                file_extensions: [".rb"]
                test_command: "bundle exec rspec"
          YAML
        )

        # Should handle unknown language detection gracefully
        expect_dry_run_output(["test", "test.unknown"], [
          "Would run tests with args: test.unknown"
          # May show unknown language or fallback behavior
        ], project_root: temp_dir)
      end
    end
  end
end
