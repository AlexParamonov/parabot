# frozen_string_literal: true

RSpec.describe "Error Handling and Recovery" do
  around do |example|
    with_thread_safe_test_environment do |temp_dir|
      create_config(temp_dir, ruby_config)
      @temp_dir = temp_dir
      example.run
    end
  end

  describe "tmux integration error handling" do
    it "handles TmuxError gracefully" do
      adapter = instance_double(Parabot::Messaging::TmuxAdapter)
      expect(adapter).to receive(:start_session).and_raise(Parabot::TmuxError, "tmux is not installed or not in PATH")

      allow(Parabot::Messaging::AdapterFactory).to receive(:create).and_return(adapter)

      expect_dry_run_output(["start"], [
        "Would start Claude session"
      ], project_root: @temp_dir)
    end
  end

  describe "test execution error handling" do
    it "handles test execution exceptions" do
      test_runner = instance_double(Parabot::TestRunner)
      allow(Parabot::TestRunner).to receive(:new).and_return(test_runner)
      allow(test_runner).to receive(:run_tests).and_raise(
        Parabot::TestExecutionError, "Test execution failed"
      )

      expect_dry_run_output(["test"], [
        "Would run tests"
      ], project_root: @temp_dir, expect_error: Parabot::TestExecutionError, with_message: "Test execution failed")
    end
  end

  describe "file system error handling" do
    it "handles permission denied or other system errors" do
      test_runner = instance_double(Parabot::TestRunner)
      allow(Parabot::TestRunner).to receive(:new).and_return(test_runner)
      allow(test_runner).to receive(:run_tests).and_raise(SystemCallError.new("Permission denied", 13))

      expect_dry_run_output(["test"], [
        "Would run tests"
      ], project_root: @temp_dir, expect_error: SystemCallError, with_message: "Permission denied")
    end

    it "handles corrupted git repository" do
      # Create corrupted git repository
      create_directory_at_path(@temp_dir, ".git")
      create_file_at_path(@temp_dir, ".git/HEAD", "invalid content")
      create_file_at_path(@temp_dir, ".git/config", "corrupted config")

      # Should still validate as git repository but handle git command failures
      expect_dry_run_output(["test"], [
        "Would run tests"
      ], project_root: @temp_dir)
    end
  end
end
