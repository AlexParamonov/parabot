# frozen_string_literal: true

require "open3"
require "ostruct"
require "fileutils"
require "shellwords"
require "tempfile"
require_relative "configuration"
require_relative "dry_run_logging"
require_relative "system"

module Parabot
  class TestRunner
    include DryRunLogging

    TestExecutionError = Class.new(StandardError)
    TestResult = Struct.new(:exit_status, :output) do
      def success?
        exit_status.zero?
      end
    end

    def initialize(messaging_adapter, language_detector, dry_run: false, config: nil, language: nil)
      @config = config || Configuration.current
      @dry_run = dry_run
      @messaging_adapter = messaging_adapter
      @language = Array(language).first
      @language_detector = language_detector
    end

    def run_tests(args: [], send_to_claude: true)
      test_command = determine_test_command_from_context(args)

      logger.info("Running tests...")
      logger.info("Executing: #{test_command}")

      result = run_command(test_command)
      test_results = format_test_results(test_command, result)
      output_file = save_test_output(test_results)

      TestResult.new(
        exit_status: result.exit_status,
        output: output_file || test_results
      )
    rescue SystemCallError => e
      logger.error("Test execution failed: #{e.message}")
      false
    rescue StandardError => e
      raise TestExecutionError, "Failed to run tests: #{e.message}"
    end

    private

    attr_reader :config, :messaging_adapter, :language, :language_detector

    def run_command(command)
      dry_run_log(command)
      return dry_run_stub if dry_run?

      execute_test_command(command)
    end

    def determine_test_command_from_context(args)
      detected_language = language || detect_language_from_context(args)

      dry_run_log("Detected language: #{detected_language}")
      build_command(detected_language, args)
    end

    def detect_language_from_context(args)
      detect_from_file_extensions(args) \
        || detect_from_directory_scanning(args) \
        || language_detector.detect_all_languages.first
    end

    def detect_from_file_extensions(args)
      extensions = args.flat_map { |arg| extract_extensions_from_path(arg) }.compact.uniq
      language_detector.find_language_from_extensions(extensions)
    end

    def detect_from_directory_scanning(args)
      directories = Array(args.select { |arg| File.directory?(arg) })

      directories.each do |dir|
        languages = language_detector.detect_all_languages(dir)
        return languages.first unless languages.empty?
      end

      nil
    end

    def extract_extensions_from_path(path)
      # Use System.determine_path to handle both absolute and relative paths
      full_path = System.determine_path(path, config.project_root)
      
      if File.exist?(full_path)
        [File.extname(full_path)]
      elsif path.include?("*") || path.include?("?")
        # Handle glob patterns - use full_path for the glob too
        Dir.glob(full_path).map { |f| File.extname(f) }.uniq
      else
        []
      end.reject(&:empty?)
    end

    def build_command(language, args)
      base_command = config.test_command(language)
      args.any? ? "#{base_command} #{args.join(' ')}"
                : base_command
    end

    def execute_test_command(command)
      temp_file = Tempfile.new("parabot_test")

      begin
        script_command = "script -q -c #{command.shellescape} /dev/null 2>&1 | tee #{temp_file.path.shellescape}"

        # Execute the streaming command
        system(script_command)
        exit_status = $?.exitstatus

        # Read the captured output
        temp_file.rewind
        output = temp_file.read

        TestResult.new(
          exit_status: exit_status,
          output: output
        )
      ensure
        temp_file.close
        temp_file.unlink
      end
    rescue SystemCallError => e
      logger.error("Failed to execute test command: #{e.message}")

      TestResult.new(
        exit_status: 1,
        output: "Error executing test: #{e.message}"
      )
    end

    def format_test_results(command, result)
      status = result.success? ? "passed" : "failed"

      <<~RESULTS
        Command: #{command}
        Status: #{status}
        Exit code: #{result.exit_status}

        Output:
        #{result.output}
      RESULTS
    end

    def save_test_output(results_text)
      output_file = Parabot::System.determine_system_path("tests_output", config.project_root)

      File.write(output_file, results_text)
      logger.info("Test results saved to #{output_file}")

      output_file
    rescue SystemCallError => e
      logger.warn("Failed to save test output to file: #{e.message}")
      nil
    end

    def dry_run_stub
      TestResult.new(
        exit_status: 0,
        output: "DRY RUN: Mock test output\n\n3 examples, 0 failures\n\nFinished in 0.123 seconds"
      )
    end

    def logger
      Parabot::System.logger
    end
  end
end
