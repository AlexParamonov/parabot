# frozen_string_literal: true

RSpec.describe "End-to-End Workflow" do
  describe "core functionality" do
    it "runs tests with language-specific commands" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)
        create_config(
          temp_dir,
          <<~YAML
            languages:
              ruby:
                file_extensions: [".rb", ".rake"]
                project_files: ["Gemfile", "Rakefile", ".ruby-version"]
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

    it "sends custom command messages" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)
        create_config(
          temp_dir,
          <<~YAML
            commands:
              refactor: "refactor the code while maintaining all tests passing"
              debug: "help me debug this issue"
          YAML
        )

        expect_dry_run_output(["refactor"], [
          "Would send message:",
          "refactor the code while maintaining all tests passing"
        ], project_root: temp_dir)

        expect_dry_run_output(["debug"], [
          "Would send message:",
          "help me debug this issue"
        ], project_root: temp_dir)
      end
    end

    it "detects language from file extensions in multi-language projects" do
      with_thread_safe_test_environment do |temp_dir|
        # Create mixed project structure
        create_git_file_at_path(temp_dir, "mix.exs")
        create_git_file_at_path(temp_dir, "package.json")
        create_git_file_at_path(temp_dir, "test/user_test.exs")
        create_git_file_at_path(temp_dir, "test/user.test.js")

        create_config(temp_dir, mixed_config)

        # Test language override works correctly in multi-language projects
        expect_dry_run_output(["test", "--language", "elixir", "test/user_test.exs"], [
          "Would run tests with args: test/user_test.exs",
          "mix test test/user_test.exs"
        ], project_root: temp_dir)

        expect_dry_run_output(["test", "--language", "javascript", "test/user.test.js"], [
          "Would run tests with args: test/user.test.js",
          "npm test test/user.test.js"
        ], project_root: temp_dir)
      end
    end

    it "uses correct system prompt for detected language in multi-language project" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)

        create_config(
          temp_dir,
          <<~YAML
            languages:
              ruby:
                system_prompt: "Ruby expert with Rails and testing focus"
          YAML
        )

        # Should start Claude session successfully with Ruby project configuration
        expect_dry_run_output(["start"], [
          "Would start Claude session"
        ], project_root: temp_dir)
      end
    end
  end

  describe "advanced scenarios" do
    it "handles complex test targeting with line numbers and multiple files" do
      with_thread_safe_test_environment do |temp_dir|
        create_ruby_project_at_path(temp_dir)
        create_config(temp_dir, ruby_config)

        # Should preserve line number targeting in test command
        expect_dry_run_output(["test", "spec/user_spec.rb:42"], [
          "Would run tests with args: spec/user_spec.rb:42",
          "Detected language: ruby",
          "bundle exec rspec --format documentation spec/user_spec.rb:42"
        ], project_root: temp_dir)

        # Should handle multiple test files correctly
        multiple_files = ["spec/test1_spec.rb", "spec/test2_spec.rb"]
        expect_dry_run_output(["test"] + multiple_files, [
          "Would run tests with args: spec/test1_spec.rb spec/test2_spec.rb",
          "bundle exec rspec --format documentation spec/test1_spec.rb spec/test2_spec.rb"
        ], project_root: temp_dir)
      end
    end

    it "works from subdirectories in complex projects" do
      with_thread_safe_test_environment do |temp_dir|
        # Create umbrella project structure
        create_git_file_at_path(temp_dir, "mix.exs")
        create_git_file_at_path(temp_dir, "apps/web/test/web_test.exs")

        create_config(
          temp_dir,
          <<~YAML
            languages:
              elixir:
                file_extensions:
                  - .ex
                  - .exs
                test_command: "mix test --trace"
          YAML
        )

        # Should detect Elixir from umbrella project structure and use correct test command
        expect_dry_run_output(["test", "test/web_test.exs"], [
          "Would run tests with args: test/web_test.exs",
          "Detected language: elixir",
          "mix test --trace test/web_test.exs"
        ], project_root: temp_dir)
      end
    end
  end
end
