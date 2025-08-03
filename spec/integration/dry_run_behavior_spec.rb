# frozen_string_literal: true

RSpec.describe "Dry Run Behavior Integration" do
  describe "comprehensive dry-run mode testing" do
    it "executes all commands in dry-run without side effects" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)

        config = {
          "commands" => {
            "testhelp" => "help with failing tests",
            "debug" => "debug the current issue"
          },
          "languages" => {
            "ruby" => {
              "file_extensions" => [".rb", ".rake"],
              "project_files" => ["Gemfile", "Rakefile", ".ruby-version", "Gemfile.lock"],
              "test_command" => "bundle exec rspec --format documentation"
            }
          }
        }

        # Create config in the temp directory
        create_config(temp_dir, config.to_yaml)

        # Test command dry-run - should show what test command would be executed
        expect_dry_run_output(["test", "spec/user_spec.rb"], [
          "Would run tests with args: spec/user_spec.rb",
          "bundle exec rspec --format documentation spec/user_spec.rb"
        ], project_root: temp_dir)

        # Start command dry-run - should show it would start Claude session
        expect_dry_run_output(["start"], [
          "Would start Claude session"
        ], project_root: temp_dir)

        # Message command dry-run - should show the message that would be sent
        expect_dry_run_output(["help me debug"], [
          "Would send message:",
          "help me debug"
        ], project_root: temp_dir)

        # Custom command dry-run - should show the custom command description
        expect_dry_run_output(["testhelp"], [
          "Would send message:",
          "help with failing tests"
        ], project_root: temp_dir)
      end
    end

    it "handles language override in dry-run mode" do
      with_thread_safe_test_environment do |temp_dir|
        create_elixir_project_at_path(temp_dir) # Project suggests Elixir

        config = {
          "languages" => {
            "elixir" => {
              "file_extensions" => [".ex", ".exs"],
              "project_files" => ["mix.exs", "mix.lock", ".formatter.exs"],
              "test_command" => "mix test"
            },
            "ruby" => {
              "file_extensions" => [".rb", ".rake"],
              "project_files" => ["Gemfile", "Rakefile", ".ruby-version", "Gemfile.lock"],
              "test_command" => "bundle exec rspec --format doc"
            }
          }
        }

        # Create config in the temp directory
        create_config(temp_dir, config.to_yaml)

        # Test language override behavior - force Ruby despite Elixir project
        expect_dry_run_output(["test", "--language", "ruby"], [
          "bundle exec rspec --format doc"
        ], exclude: ["mix test"], project_root: temp_dir)
      end
    end

    it "shows complex argument processing in dry-run" do
      with_thread_safe_test_environment do |temp_dir|
        create_kotlin_project_at_path(temp_dir)

        config = {
          "languages" => {
            "kotlin" => {
              "file_extensions" => [".kt"],
              "project_files" => ["build.gradle", "build.gradle.kts", "gradlew"],
              "test_command" => "./gradlew test"
            }
          }
        }

        # Create config in the temp directory
        create_config(temp_dir, config.to_yaml)

        complex_args = [
          "src/test/kotlin/UserTest.kt",
          "src/test/kotlin/IntegrationTest.kt",
          "src/test/kotlin/UnitTest.kt"
        ]

        # Test that dry-run handles multiple arguments correctly
        expect_dry_run_output(["test"] + complex_args, [
          "Would run tests with args: #{complex_args.join(' ')}"
        ], project_root: temp_dir)
      end
    end
  end

  describe "dry-run validation and error checking" do
    it "validates configuration in dry-run without executing commands" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)

        # Test behavior with valid configuration - should succeed in dry-run
        expect_dry_run_output(["test"], [
          "Would run tests with args:"
        ], project_root: temp_dir)
      end
    end
  end

  describe "dry-run output formatting and clarity" do
    it "executes commands in dry-run mode without side effects" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)

        # Test that dry-run mode executes major commands without errors
        expect { dry_run_cli_command(["test"]) }.not_to raise_error
        expect { dry_run_cli_command(["start"]) }.not_to raise_error
        expect { dry_run_cli_command(["help debug user auth"]) }.not_to raise_error
      end
    end
  end

  describe "dry-run mode edge cases" do
    it "handles dry-run with invalid arguments gracefully" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)

        # Test that dry-run handles invalid arguments without failing
        # Note: dry-cli filters out invalid options, so args will be empty
        expect_dry_run_output(["test", "--invalid-option"], [
          "Would run tests with args: "
        ])
      end
    end

    it "shows dry-run behavior for commands with no arguments" do
      with_thread_safe_test_environment do |temp_dir|
        create_elixir_project_at_path(temp_dir)

        # Test dry-run behavior when no arguments are provided
        expect_dry_run_output(["test"], [
          "Would run tests"
        ])
      end
    end

    it "handles dry-run when configuration is missing" do
      with_thread_safe_test_environment do |temp_dir|
        create_kotlin_project_at_path(temp_dir)
        # No configuration file - should use defaults

        # Test that dry-run works with default configuration
        expect_dry_run_output(["test"], [
          "Would run tests"
        ])
      end
    end

    it "shows what would happen with very long command lines" do
      with_thread_safe_test_environment do |temp_dir|
        create_javascript_project_at_path(temp_dir)

        # Test behavior with many test file arguments
        long_file_list = (1..20).map { |i| "test/component_#{i}.test.js" }

        expect_dry_run_output(["test"] + long_file_list, [
          "Would run tests with args: #{long_file_list.join(' ')}"
        ])
      end
    end
  end
end
