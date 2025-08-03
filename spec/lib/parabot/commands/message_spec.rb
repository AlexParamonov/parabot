# frozen_string_literal: true

RSpec.describe Parabot::Commands::Message do
  describe "simple message sending behavior" do
    it "sends message directly to Claude with mandatory instructions" do
      with_thread_safe_test_environment do |temp_dir|
        expect_dry_run_output(["message", "help me debug this issue"], [
          "help me debug this issue"
        ], project_root: temp_dir)
      end
    end

    it "sends implicit messages without command prefix" do
      with_thread_safe_test_environment do |temp_dir|
        expect_dry_run_output(["hello world"], [
          "hello world"
        ], project_root: temp_dir)
      end
    end
  end

  describe "dry-run mode behavior" do
    it "shows dry-run output with mandatory instructions" do
      with_thread_safe_test_environment do |temp_dir|
        expect_dry_run_output(
          ["message", "test message"],
          ["test message"],
          project_root: temp_dir
        )
      end
    end
  end

  describe "message content handling" do
    it "handles empty messages gracefully" do
      with_thread_safe_test_environment do |temp_dir|
        expect_dry_run_output(["message", ""], [
          "Would send message:"
        ], project_root: temp_dir)
      end
    end

    it "preserves special characters and formatting in messages" do
      with_thread_safe_test_environment do |temp_dir|
        special_message = "Help with `code blocks`, *emphasis*, and 'quotes' in markdown"

        expect_dry_run_output(["message", special_message], [
          special_message
        ], project_root: temp_dir)
      end
    end

    it "handles very long messages without truncation" do
      with_thread_safe_test_environment do |temp_dir|
        long_message = "This is a very long message that contains lots of details about the issue I'm facing. " * 10

        expect_dry_run_output(["message", long_message], [
          long_message
        ], project_root: temp_dir)
      end
    end

    it "preserves message formatting and whitespace structure" do
      with_thread_safe_test_environment do |temp_dir|
        formatted_message = <<~MSG.chomp
          Please help me with:
          1. First issue
          2. Second issue
             - Sub-point A
             - Sub-point B
        MSG

        expect_dry_run_output(["message", formatted_message], [
          "Please help me with:",
          "1. First issue",
          "2. Second issue",
          "   - Sub-point A",
          "   - Sub-point B"
        ], project_root: temp_dir)
      end
    end
  end

  describe "message content handling" do
    it "works with any project structure (language agnostic)" do
      with_thread_safe_test_environment do |temp_dir|
        # Create complex project structure - should not matter for message command
        create_directory_at_path(temp_dir, "src/components")
        create_directory_at_path(temp_dir, "src/services")
        create_git_file_at_path(temp_dir, "random_file.xyz", "unknown content")

        expect_dry_run_output(["message", "help debug this issue"], [
          "help debug this issue"
        ], project_root: temp_dir)
      end
    end
  end
end
