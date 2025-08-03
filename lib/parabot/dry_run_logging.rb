# frozen_string_literal: true

module Parabot
  # Module for dry run logging functionality
  # Provides a clean interface for logging dry run operations
  module DryRunLogging
    private

    def dry_run_log(message)
      return logger.debug(message) unless dry_run?

      message ||= "nil"

      # for every line in  the message, adds "DRY RUN: " prefix
      puts message.split("\n").map { |line| "DRY RUN: #{line}" }.join("\n")
    end

    def dry_run?
      !!@dry_run
    end
  end
end
