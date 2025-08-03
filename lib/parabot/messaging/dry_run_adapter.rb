# frozen_string_literal: true

require_relative "adapter"
require_relative "../dry_run_logging"

module Parabot
  module Messaging
    # Dry-run implementation of the MessagingAdapter that logs actions without executing them
    class DryRunAdapter < Adapter
      include DryRunLogging

      def initialize(dry_run: true, **_kwargs)
        @dry_run = dry_run
      end

      # @param message [String] the message to send to Claude
      # @return [Boolean] always true (simulated success)
      def send_message(message)
        dry_run_log "Would send message to Claude:"
        puts message
        true
      end

      # @param system_prompt [String, nil] optional system prompt
      # @return [Boolean] always true (simulated success)
      def start_session(system_prompt: nil)
        dry_run_log "Would start Claude session"
        if system_prompt
          dry_run_log "Would use system prompt: #{system_prompt[0..100]}#{'...' if system_prompt.length > 100}"
        else
          dry_run_log "Would start without system prompt"
        end
        true
      end

      # @return [Boolean] always true (simulated success)
      def end_session
        dry_run_log "Would end Claude session"
        true
      end

      # @return [Boolean] always true (simulated success)
      def abort
        dry_run_log "Would send abort command (ESC key) to Claude"
        true
      end

      # @return [Boolean] always true (simulated active session)
      def session_active?
        dry_run_log "Would check if Claude session is active"
        true
      end
    end
  end
end
