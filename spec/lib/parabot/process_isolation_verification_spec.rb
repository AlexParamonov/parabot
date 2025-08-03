# frozen_string_literal: true

require_relative "../../spec_helper"

RSpec.describe "Process-level isolation verification" do
  describe "thread-safe helpers across processes" do
    it "creates unique directories across simulated parallel processes" do
      # Simulate multiple processes by varying process-related identifiers
      directories = []

      # Create multiple test environments as if from different processes
      5.times do |_i|
        with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
          directories << temp_dir

          # Verify directory is unique and contains expected components
          expect(temp_dir).to match(/parabot-test-\d+-\d+-\d+-[a-f0-9]{8}/)
          expect(Dir.exist?(temp_dir)).to be true

          # Create project to verify git operations work
          create_ruby_project_at_path(temp_dir)

          detector = Parabot::LanguageDetector.new
          result = detector.detect_all_languages(temp_dir)
          expect(result).to include(:ruby)
        end
      end

      # All directories should be unique (this verifies process isolation)
      expect(directories.uniq.length).to eq(5)

      # All directories should be cleaned up after test
      directories.each do |dir|
        expect(Dir.exist?(dir)).to be false
      end
    end


    it "handles git operations safely across process boundaries" do
      git_repos = []

      # Simulate parallel git operations
      4.times do |_i|
        with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
          # Each "process" creates its own git repo
          create_elixir_project_at_path(temp_dir)
          create_javascript_project_at_path(temp_dir)

          # Verify git repository is properly initialized
          expect(Dir.exist?(File.join(temp_dir, ".git"))).to be(true), "Git repository not initialized at #{temp_dir}"

          # Verify git sees the files with robust command execution
          git_command = "git -C #{temp_dir.shellescape} ls-files --cached --others --exclude-standard"
          git_output = `#{git_command} 2>&1`
          expect($?.success?).to be(true), "Git command failed: #{git_output}"

          git_files = git_output.split("\n").reject(&:empty?)
          expect(git_files).to include("mix.exs", "package.json")

          # Verify git status works and repository is in expected state
          git_status_output = `git -C #{temp_dir.shellescape} status --porcelain 2>&1`
          expect($?.success?).to be(true), "Git status command failed: #{git_status_output}"

          # Verify language detection works
          result = Parabot::LanguageDetector.detect_with_all_languages(temp_dir)
          expect(result).to include(:elixir, :javascript)

          git_repos << temp_dir
        end
      end

      # All git repos should have been unique
      expect(git_repos.uniq.length).to eq(4)

      # All should be cleaned up
      git_repos.each do |repo_path|
        expect(Dir.exist?(repo_path)).to be false
      end
    end
  end

  describe "performance characteristics for parallel execution" do
    it "measures overhead of process-like isolation" do
      require "benchmark"

      # Measure serial execution time
      serial_time = Benchmark.realtime do
        3.times do |_i|
          with_thread_safe_test_environment do |temp_dir, _test_home, _test_config_dir|
            create_ruby_project_at_path(temp_dir)
            detector = Parabot::LanguageDetector.new
            detector.detect_all_languages(temp_dir)
          end
        end
      end

      puts "Serial execution of 3 test environments: #{(serial_time * 1000).round(2)}ms"

      # This should be reasonably fast for parallel execution to be worthwhile
      expect(serial_time).to be < 0.5 # Under 500ms for 3 test environments

      # Calculate theoretical parallel speedup
      single_test_time = serial_time / 3
      puts "Average single test environment setup: #{(single_test_time * 1000).round(2)}ms"

      # If parallel execution adds 200ms overhead per process, calculate break-even
      parallel_overhead = 0.2 # 200ms per process
      cores = 4

      parallel_time_estimate = (serial_time / cores) + parallel_overhead
      speedup_ratio = serial_time / parallel_time_estimate

      puts "Estimated parallel speedup ratio: #{speedup_ratio.round(2)}x"
      puts "Parallel execution recommended: #{speedup_ratio > 1.5 ? 'YES' : 'NO'}"
    end
  end
end
