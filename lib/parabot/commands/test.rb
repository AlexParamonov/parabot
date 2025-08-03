# frozen_string_literal: true

module Parabot
  module Commands
    class Test < Base
      desc "Run tests and send results to Claude"

      argument :files, type: :array, required: false, desc: "Test files or arguments to pass to test command"

      def call(files: [], **options)
        init(**options)

        test_args = files || []
        dry_run_log("Would run tests with args: #{test_args.join(' ')}")

        test_results = execute_tests(test_args)
        message = build_message(test_results)
        send_message(message)

      rescue TestExecutionError => e
        logger.error("Test execution failed: #{e.message}")
        raise
      rescue StandardError => e
        handle_unexpected_error(e)
        raise
      end

      private

      def execute_tests(test_args)
        logger.info("Running tests with command detection...")

        test_runner.run_tests(args: test_args).tap do |test_results|
          raise TestExecutionError unless test_results
        end
      end

      def build_message(test_results)
        config.test_analysis_prompt.gsub("{{results}}", test_results.output)
      end
    end
  end
end
