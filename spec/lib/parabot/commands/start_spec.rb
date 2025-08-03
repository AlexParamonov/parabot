# frozen_string_literal: true

RSpec.describe Parabot::Commands::Start do
  it "shows dry-run output indicating session would be started" do
    with_thread_safe_test_environment do |temp_dir|
      expect_dry_run_output(["start"], [
        "Would start Claude session using messaging adapter:"
      ], project_root: temp_dir)
    end
  end

  describe "error handling and validation behavior" do
    it "raises with corrupted config file" do
      with_thread_safe_test_environment do |temp_dir|
        create_config(temp_dir, "[invalid syntax")

        expect do
          expect_dry_run_output(["start"], project_root: temp_dir)
        end.to raise_error(Parabot::ConfigurationError, /Failed to load configuration/)
      end
    end
  end
end
