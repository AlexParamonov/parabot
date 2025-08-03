# frozen_string_literal: true

RSpec.describe Parabot::CLI do
  let(:console_output) { StringIO.new }

  describe "command execution" do
    it "executes version command without side effects" do
      with_thread_safe_test_environment do |_temp_dir|
        run_cli_command(["version"], out: console_output)

        expect(console_output.string).to include("Parabot", Parabot::VERSION)
      end
    end

    it "shows help when requested" do
      expect do
        run_cli_command(["--help"], out: console_output)
      end.to raise_error(CommandHelpers::SystemExitWrapper)
      expect(console_output.string).to include("Commands:")
    end
  end

  describe "command aliases" do
    it "executes version via -v alias" do
      run_cli_command(["-v"], out: console_output)

      expect(console_output.string).to include("Parabot", Parabot::VERSION)
    end

    it "executes start command via s alias using dry-run" do
      with_thread_safe_test_environment do |temp_dir|
        expect_dry_run_output(["s"], ["Would start Claude session"], project_root: temp_dir)
      end
    end

    it "executes message command via m alias using dry-run" do
      with_thread_safe_test_environment do |temp_dir|
        expect_dry_run_output(["m", "test message"], ["test message"], project_root: temp_dir)
      end
    end
  end

  describe "custom command handling" do
    it "recognizes and executes custom commands from configuration" do
      with_thread_safe_test_environment do |temp_dir|
        create_config(
          temp_dir,
          <<~YAML
            commands:
              testhelp: "help with the failing test"
              review: "review my recent changes"
          YAML
        )
        # Test actual custom command execution with dry-run
        expect_dry_run_output(["testhelp"], ["help with the failing test"], project_root: temp_dir)
      end
    end

    it "passes additional arguments to custom commands" do
      with_thread_safe_test_environment do |temp_dir|
        create_config(
          temp_dir,
          <<~YAML
            commands:
              debug: "help me debug this issue"
          YAML
        )
        # Test custom command with additional arguments
        additional_args = "with specific file.rb"
        expected_message = "help me debug this issue #{additional_args}"

        expect_dry_run_output(["debug", "with", "specific", "file.rb"], ["help me debug this issue with specific file.rb"], project_root: temp_dir)
      end
    end
  end

  describe "argument parsing and validation" do
    it "handles global options correctly with test command" do
      with_thread_safe_test_environment do |temp_dir|
        create_config(
          temp_dir,
          <<~YAML
            languages:
              ruby:
                file_extensions: [".rb"]
                test_command: "bundle exec rspec --format documentation"
          YAML
        )

        expect_dry_run_output(["test", "--language", "ruby"], ["Would run tests with args:", "bundle exec rspec --format documentation"], project_root: temp_dir)
      end
    end

    it "preserves argument order for flexible option placement" do
      with_thread_safe_test_environment do |temp_dir|
        create_git_file_at_path(temp_dir, "spec/file_spec.rb", "# Test file")

        create_config(
          temp_dir,
          <<~YAML
            languages:
              ruby:
                file_extensions: [".rb"]
                test_command: "bundle exec rspec"
          YAML
        )

        # Test various argument orders with actual command execution
        argument_patterns = [
          ["test", "--dry-run", "spec/file_spec.rb"],
          ["--dry-run", "test", "spec/file_spec.rb"],
          ["test", "spec/file_spec.rb", "--dry-run"]
        ]

        argument_patterns.each do |args|
          expect_dry_run_output(args, ["Would run tests with args: spec/file_spec.rb"], project_root: temp_dir)
        end
      end
    end

    it "handles quoted arguments with spaces in message command" do
      with_thread_safe_test_environment do |temp_dir|
        message_with_spaces = "help me debug this complex issue"

        # Test actual argument parsing with dry-run mode
        expect_dry_run_output(["message", message_with_spaces], ["help me debug this complex issue"], project_root: temp_dir)
      end
    end
  end

  describe "error handling during startup" do
    it "handles configuration loading errors gracefully" do
      with_thread_safe_test_environment do |temp_dir|
        create_config(temp_dir, "[invalid syntax")
        expect do
          run_cli_command(["help", "--project-root", temp_dir], out: console_output)
        end.to raise_error(CommandHelpers::SystemExitWrapper)
      end
    end

    it "validates required arguments for message command" do
      with_thread_safe_test_environment do |_temp_dir|
        expect do
          run_cli_command(["message"], out: console_output) # message requires an argument
        end.to raise_error(CommandHelpers::SystemExitWrapper)

        expect(console_output.string).to include("message").or include("required")
      end
    end
  end

  describe "help system integration" do
    it "displays help when no arguments provided" do
      with_thread_safe_test_environment do |temp_dir|
        expect_help_output([], ["Commands:"], project_root: temp_dir)
      end
    end

    it "shows help for --help flag" do
      with_thread_safe_test_environment do |temp_dir|
        expect_help_output(["--help"], ["Commands:"], project_root: temp_dir)
      end
    end

    it "integrates custom commands in commands listing" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)

        create_config(
          temp_dir,
          <<~YAML
            commands:
              testhelp: "help with failing tests"
              review: "review code changes"
          YAML
        )

        # Test actual custom commands listing behavior
        run_cli_command(["commands"], out: console_output)

        expect(console_output.string).to include("testhelp")
        expect(console_output.string).to include("review")
      end
    end
  end

  describe "environment and dependency validation" do
    it "validates git repository requirement for project commands" do
      with_thread_safe_test_environment do |temp_dir|
        FileUtils.rm_rf(File.join(temp_dir, ".git")) # Ensure no git repo exists

        expect_dry_run_output(["test", "--project-root", temp_dir], [
          "Warning: Not running in a git repository. Some features may be limited.",
          "Would run tests with args:",
          "Detected language: unknown"
        ], project_root: temp_dir)
      end
    end
  end
end
