# frozen_string_literal: true

require_relative "parabot/version"
require_relative "parabot/errors"
require_relative "parabot/configuration"
require_relative "parabot/language_detector"
require_relative "parabot/tmux_manager"
require_relative "parabot/test_runner"
require_relative "parabot/cli"

module Parabot
  class Error < StandardError; end

  # Main entry point for the CLI
  def self.start(args = ARGV)
    CLI.start(args)
  rescue Parabot::Error => e
    logger.error(e.message)
    exit(1)
  rescue StandardError => e
    logger.error("Unexpected error: #{e.message}")
    logger.debug(e.backtrace.join("\n"))
    exit(1)
  end

  def self.logger
    require "semantic_logger"
    SemanticLogger["Parabot"]
  end
end
