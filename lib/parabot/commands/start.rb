# frozen_string_literal: true

module Parabot
  module Commands
    class Start < Base
      desc "Start Claude in a new tmux pane"

      def call(**)
        init(**)
        dry_run_log "Would start Claude session using messaging adapter: #{config.messaging_adapter}"

        start_claude_session
      rescue TmuxError => e
        handle_tmux_error(e)
      rescue StandardError => e
        handle_unexpected_error(e)
      end

      private

      def start_claude_session
        messaging_adapter.start_session()
      end

      def handle_tmux_error(error)
        logger.error("Failed to start Claude session: #{error.message}")
      end

      def handle_unexpected_error(error)
        logger.error("Unexpected error: #{error.message}")
        logger.debug(error.backtrace.join("\n")) if options[:verbose]
      end
    end
  end
end
