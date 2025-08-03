# frozen_string_literal: true

require_relative "../../spec_helper"

RSpec.describe "Git test isolation safety" do
  def do_dry_run(dir)
    expect_dry_run_output(["test"], [
      "Would run tests with args:"
    ], project_root: dir)
  end

  describe "environment isolation" do
    it "does not modify global git configuration" do
      # Capture original global config with better error handling
      original_global_name = capture_global_git_config("user.name")
      original_global_email = capture_global_git_config("user.email")

      with_thread_safe_test_environment do |temp_dir|
        do_dry_run(temp_dir)
      end

      # Verify global config unchanged
      final_global_name = capture_global_git_config("user.name")
      final_global_email = capture_global_git_config("user.email")

      expect(final_global_name).to eq(original_global_name),
                                   "Global git user.name changed from '#{original_global_name}' to '#{final_global_name}'"
      expect(final_global_email).to eq(original_global_email),
                                    "Global git user.email changed from '#{original_global_email}' to '#{final_global_email}'"
    end

    it "does not leak environment variables" do
      original_home = ENV.fetch("HOME", nil)
      original_xdg = ENV.fetch("XDG_CONFIG_HOME", nil)

      with_thread_safe_test_environment do |temp_dir|
        # Inside test, ENV should be modified to isolated values
        test_home = "#{temp_dir}/home"
        expect(ENV.fetch("HOME", nil)).to eq(test_home),
                                          "Expected HOME to be isolated to test directory, but was: #{ENV.fetch('HOME', nil)}"
        expect(ENV.fetch("HOME", nil)).not_to eq(original_home),
                                              "HOME should not match original value during isolated test"

        do_dry_run(temp_dir)
      end

      # After test, ENV should be restored
      expect(ENV.fetch("HOME", nil)).to eq(original_home),
                                        "HOME was not properly restored after test: expected '#{original_home}', got '#{ENV.fetch('HOME', nil)}'"
      expect(ENV.fetch("XDG_CONFIG_HOME", nil)).to eq(original_xdg),
                                                   "XDG_CONFIG_HOME was not properly restored after test"
    end

    it "does not pollute user's git repository" do
      # Check if we're in a git repo initially
      in_git_repo = system("git rev-parse --is-inside-work-tree > /dev/null 2>&1")

      if in_git_repo
        # Get original git status with better error handling
        original_status = capture_git_status
        original_files = capture_git_files
        original_head = capture_git_head

        with_thread_safe_test_environment do |temp_dir|
          # Verify we're in isolated git repo, not the original
          isolated_head = capture_git_head(temp_dir)
          expect(isolated_head).not_to eq(original_head),
                                       "Test is not properly isolated - using same git repository"

          do_dry_run(temp_dir)
        end

        # Verify user's repo is completely unchanged
        final_status = capture_git_status
        final_files = capture_git_files
        final_head = capture_git_head

        expect(final_status).to eq(original_status),
                                "Git status changed in user repository after test"
        expect(final_files).to eq(original_files),
                               "Git tracked files changed in user repository after test"
        expect(final_head).to eq(original_head),
                              "Git HEAD changed in user repository after test"
      end
    end
  end

  describe "test failure safety" do
    it "handles git command failures gracefully" do
      with_thread_safe_test_environment do |temp_dir|
        # Create files but don't track them in git
        create_git_file_at_path(temp_dir, "test.rb", "puts 'hello'")
        create_git_file_at_path(temp_dir, "package.json", '{"name": "test"}')

        # Remove .git directory to simulate non-git environment
        FileUtils.rm_rf(File.join(temp_dir, ".git"))

        detector = Parabot::LanguageDetector.new

        # This should handle git command failure gracefully and return unknown
        result = detector.detect_all_languages(temp_dir)
        expect(result).to eq([:unknown]),
                          "Expected [:unknown] when git commands fail, but got: #{result}"

        # Verify directory and environment are still properly isolated
        expect(File.exist?(File.join(temp_dir, "test.rb"))).to be true
        expect(File.exist?(File.join(temp_dir, "package.json"))).to be true
      end
    end
  end

  private

  # Helper methods for more robust git operations
  def capture_global_git_config(key)
    result = `git config --global #{key} 2>/dev/null`.strip
    $?.success? ? result : ""
  end

  def capture_git_status(directory = ".")
    result = `git -C #{directory.shellescape} status --porcelain 2>/dev/null`.strip
    $?.success? ? result : "<git-error>"
  end

  def capture_git_files(directory = ".")
    result = `git -C #{directory.shellescape} ls-files 2>/dev/null`.strip
    $?.success? ? result : "<git-error>"
  end

  def capture_git_head(directory = ".")
    result = `git -C #{directory.shellescape} rev-parse HEAD 2>/dev/null`.strip
    $?.success? ? result : "<no-git>"
  end
end
