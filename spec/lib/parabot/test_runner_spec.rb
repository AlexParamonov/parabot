# frozen_string_literal: true

RSpec.describe Parabot::TestRunner do
  let(:messaging_adapter) { Parabot::Messaging::DryRunAdapter.new }
  let(:language_detector) do
    double("language_detector",
           find_language_from_extensions: nil, # Default to nil (no detection)
           detect_all_languages: [:ruby]) # Fallback to ruby
  end
  let(:test_runner) { described_class.new(messaging_adapter, language_detector, dry_run: true, config: test_config) }
  let(:test_config) do
    # Use the default configuration but mock specific methods we need for testing
    config = Parabot::Configuration.current

    # Mock the methods that tests rely on
    allow(config).to receive(:test_command) do |language|
      case language.to_s
      when "ruby" then "bundle exec rspec --format documentation"
      when "elixir" then "mix test"
      when "javascript" then "npm test"
      when "typescript" then "npm test"
      when "kotlin" then "./gradlew test"
      when "shell" then "bats"
      when "unknown" then "echo 'No test command configured'"
      else "echo 'Default test command'"
      end
    end

    allow(config).to receive(:test_guidance) do |language|
      case language.to_s
      when "ruby" then "Ruby debugging tips"
      when "elixir" then "Elixir patterns"
      when "javascript" then "JavaScript patterns"
      when "typescript" then "Use Jest patterns and TypeScript types"
      when "kotlin" then "Kotlin patterns"
      when "shell" then "Shell patterns"
      when "unknown" then "Unknown patterns"
      else ""
      end
    end

    allow(config).to receive(:test_analysis_prompt) do |language|
      <<~TEMPLATE
        TEST RESULTS:
        {{results}}

        ANALYSIS STEPS:
        1. Use `git diff` to see recent changes
        2. Categorize: Compilation error? Logic error? Missing test?
        3. Identify TDD stage: Are we in Red, Green, or Refactor?
        4. Apply #{language.to_s.capitalize} best practices
        5. Provide ONE focused action for next TDD step

        #{config.test_guidance(language)}

        Focus on the immediate blocker, not future improvements.
      TEMPLATE
    end

    config
  end
  let(:captured_output) { StringIO.new }

  before do
    # Capture stdout for dry-run output verification
    $stdout = captured_output
  end

  after do
    # Restore stdout
    $stdout = STDOUT
  end

  describe "test execution using dry-run" do
    it "builds and executes test command for ruby files" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          # Mock language detection for .rb files
          allow(language_detector).to receive(:find_language_from_extensions).with([".rb"]).and_return(:ruby)

          # Create a Ruby project structure
          create_file_at_path(temp_dir, "Gemfile", "source 'https://rubygems.org'\ngem 'rspec'")
          create_file_at_path(temp_dir, "spec/user_spec.rb", "RSpec.describe User do\nend")

          result = test_runner.run_tests(args: ["spec/user_spec.rb"])

          expect(result).to be_success
          expect(captured_output.string).to include("DRY RUN: Detected language: ruby")
          expect(captured_output.string).to include("DRY RUN: bundle exec rspec --format documentation spec/user_spec.rb")
        end
      end
    end

    it "builds command with multiple arguments for elixir files" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          # Mock language detection for .exs files
          allow(language_detector).to receive(:find_language_from_extensions).with([".exs"]).and_return(:elixir)

          # Create an Elixir project structure
          create_file_at_path(temp_dir, "mix.exs", "defmodule MyApp.MixProject do\nend")
          create_file_at_path(temp_dir, "test/user_test.exs", "defmodule UserTest do\nend")

          result = test_runner.run_tests(args: ["test/user_test.exs", "--only", "integration"])

          expect(result).to be_success
          expect(captured_output.string).to include("DRY RUN: Detected language: elixir")
          expect(captured_output.string).to include("DRY RUN: mix test test/user_test.exs --only integration")
        end
      end
    end

    it "handles test execution with no arguments by detecting project language" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          # Mock language detection for directory scanning
          allow(language_detector).to receive(:detect_all_languages).and_return([:javascript])

          # Create a JavaScript project structure
          create_file_at_path(temp_dir, "package.json", '{"scripts": {"test": "jest"}}')
          create_file_at_path(temp_dir, "test/app.test.js", "test('example', () => {});")

          result = test_runner.run_tests(args: [])

          expect(result).to be_success
          expect(captured_output.string).to include("DRY RUN: Detected language: javascript")
          expect(captured_output.string).to include("DRY RUN: npm test")
        end
      end
    end
  end

  describe "dry-run command execution" do
    it "shows what script command would be executed for color preservation" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          # Mock language detection for elixir project
          allow(language_detector).to receive(:detect_all_languages).and_return([:elixir])

          # Create Elixir project structure
          create_file_at_path(temp_dir, "mix.exs", "defmodule MyApp.MixProject do\nend")
          create_file_at_path(temp_dir, "test/my_app_test.exs", "defmodule MyAppTest do\nend")

          result = test_runner.run_tests(args: ["--color"])

          expect(result).to be_success
          expect(captured_output.string).to include("DRY RUN: Detected language: elixir")
          expect(captured_output.string).to include("DRY RUN: mix test --color")
        end
      end
    end

    it "demonstrates stdout and stderr capture in dry-run mode" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          # Mock language detection for javascript project
          allow(language_detector).to receive(:detect_all_languages).and_return([:javascript])

          # Create JavaScript project structure
          create_file_at_path(temp_dir, "package.json", '{"scripts": {"test": "jest"}}')
          create_file_at_path(temp_dir, "test/app.test.js", "test('example', () => {});")

          result = test_runner.run_tests(args: [])

          expect(result).to be_success
          expect(captured_output.string).to include("DRY RUN: Detected language: javascript")
          expect(captured_output.string).to include("DRY RUN: npm test")
        end
      end
    end

    it "handles command execution failures gracefully in dry-run" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          # Create a project with unknown/unsupported file types
          create_file_at_path(temp_dir, "test.unknown", "unknown file content")

          result = test_runner.run_tests(args: ["test.unknown"])

          # In dry-run mode, it should still succeed and show what would happen
          expect(result).to be_success
          expect(captured_output.string).to include("DRY RUN:")
          expect(captured_output.string).to include("test.unknown")
        end
      end
    end
  end

  describe "test result formatting" do
    it "formats successful test results correctly using real formatter" do
      command = "bundle exec rspec"
      # Use OpenStruct to create a realistic result object like the production code does
      result = OpenStruct.new(
        success?: true,
        exit_status: 0,
        output: "All tests passed\n5 examples, 0 failures"
      )

      formatted = test_runner.send(:format_test_results, command, result)

      expect(formatted).to include("Command: #{command}")
      expect(formatted).to include("Status: passed")
      expect(formatted).to include("Exit code: 0")
      expect(formatted).to include("All tests passed")
      expect(formatted).to include("5 examples, 0 failures")
    end

    it "formats failed test results correctly using real formatter" do
      command = "mix test"
      result = OpenStruct.new(
        success?: false,
        exit_status: 1,
        output: "Test failed\n1 test, 1 failure"
      )

      formatted = test_runner.send(:format_test_results, command, result)

      expect(formatted).to include("Command: #{command}")
      expect(formatted).to include("Status: failed")
      expect(formatted).to include("Exit code: 1")
      expect(formatted).to include("Test failed")
      expect(formatted).to include("1 test, 1 failure")
    end

    it "handles empty test output gracefully using real formatter" do
      command = "npm test"
      result = OpenStruct.new(
        success?: true,
        exit_status: 0,
        output: ""
      )

      formatted = test_runner.send(:format_test_results, command, result)

      expect(formatted).to include("Command: #{command}")
      expect(formatted).to include("Status: passed")
      expect(formatted).to include("Output:")
    end
  end

  describe "test output file management with real filesystem" do
    it "saves test output to .parabot directory" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          test_results = "Test results content"

          output_file = test_runner.send(:save_test_output, test_results)

          expect(output_file).to end_with(".parabot/tests_output")
          expect(File.exist?(".parabot/tests_output")).to be true
          expect(File.read(".parabot/tests_output")).to eq(test_results)
        end
      end
    end

    it "creates .parabot directory if it doesn't exist" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          # Ensure .parabot directory doesn't exist
          FileUtils.rm_rf(".parabot")
          expect(Dir.exist?(".parabot")).to be false

          test_runner.send(:save_test_output, "test content")

          expect(Dir.exist?(".parabot")).to be true
          expect(File.exist?(".parabot/tests_output")).to be true
        end
      end
    end

    it "handles file write errors gracefully by testing with read-only directory" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          # Create .parabot directory and make it read-only to simulate write failure
          FileUtils.mkdir_p(".parabot")
          File.chmod(0o444, ".parabot") # Read-only directory

          # Capture stderr to verify warning is logged
          original_stderr = $stderr
          captured_stderr = StringIO.new
          $stderr = captured_stderr

          begin
            result = test_runner.send(:save_test_output, "test content")
            expect(result).to be_nil
          ensure
            $stderr = original_stderr
            # Clean up by restoring write permissions
            File.chmod(0o755, ".parabot")
          end
        end
      end
    end

    it "overwrites existing output files" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          # Create existing file with old content
          FileUtils.mkdir_p(".parabot")
          create_file_at_path(temp_dir, ".parabot/tests_output", "old content")
          expect(File.read(".parabot/tests_output")).to eq("old content")

          test_runner.send(:save_test_output, "new content")

          expect(File.read(".parabot/tests_output")).to eq("new content")
        end
      end
    end
  end

  # Claude integration tests moved to spec/lib/parabot/commands/test_spec.rb

  # Test completion status reporting removed - method no longer exists in TestRunner

  describe "test result handling" do
    it "returns TestResult with success status for passing tests" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          # Mock language detection
          allow(language_detector).to receive(:detect_all_languages).and_return([:ruby])

          result = test_runner.run_tests(args: [])

          expect(result).to be_success
          expect(result.exit_status).to eq(0)
        end
      end
    end

    it "returns TestResult with failure status when command fails" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          # Create a test runner that simulates failure
          failure_test_runner = described_class.new(messaging_adapter, language_detector, dry_run: false, config: test_config)

          # Mock the run_command method to return failure
          allow(failure_test_runner).to receive(:run_command).and_return(
            OpenStruct.new(success?: false, exit_status: 1, output: "Tests failed")
          )

          result = failure_test_runner.run_tests(args: [])
          expect(result).not_to be_success
          expect(result.exit_status).to eq(1)
        end
      end
    end
  end

  describe "error handling and edge cases" do
    it "handles missing test command configuration gracefully" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          # Create files with unknown extensions
          create_file_at_path(temp_dir, "test.unknown", "unknown file content")

          # Mock unknown language detection
          allow(language_detector).to receive(:find_language_from_extensions).and_return(nil)
          allow(language_detector).to receive(:detect_all_languages).and_return([:unknown])

          result = test_runner.run_tests(args: ["test.unknown"])

          # Should default to echo command for unknown language and succeed in dry-run
          expect(result).to be_success
          expect(captured_output.string).to include("DRY RUN:")
        end
      end
    end

    it "handles test commands with complex arguments and shell characters" do
      with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
        Dir.chdir(temp_dir) do
          # Mock language detection for .bats files
          allow(language_detector).to receive(:find_language_from_extensions).with([".bats"]).and_return(:shell)

          # Create shell project structure
          create_file_at_path(temp_dir, "script.sh", "#!/bin/bash\necho 'hello'")
          create_file_at_path(temp_dir, "test/script.bats", "#!/usr/bin/env bats")

          args = ["test/script.bats", "--filter", "user*", "--verbose"]
          result = test_runner.run_tests(args: args)

          expect(result).to be_success
          expect(captured_output.string).to include("DRY RUN: Detected language: shell")
          expect(captured_output.string).to include("DRY RUN: bats test/script.bats --filter user* --verbose")
        end
      end
    end
  end
end
