# frozen_string_literal: true

require_relative "adapter"
require_relative "../tmux_manager"

module Parabot
  module Messaging
    # Tmux implementation of the MessagingAdapter
    class TmuxAdapter < Adapter
      attr_reader :tmux_manager

      def initialize(dry_run: false, **_kwargs)
        @tmux_manager = TmuxManager.new(dry_run: dry_run)
      end

      # @param message [String] the message to send to Claude
      # @return [Boolean] true if message was sent successfully
      def send_message(message)
        tmux_manager.send_to_claude(message)
      end

      # @param system_prompt [String, nil] optional system prompt
      # @return [Boolean] true if Claude session was started successfully
      def start_session(system_prompt: nil)
        tmux_manager.start_claude_session(system_prompt: system_prompt)
      end

      # @return [Boolean] true if session was ended successfully
      def end_session
        session = tmux_manager.find_claude_session
        return false unless session

        target = tmux_manager.find_claude_target(session)

        # Send Ctrl+C then exit command
        send_cmd("tmux send-keys -t #{session}:#{target.tr(':', '.')} C-c")
        sleep(0.2)
        send_cmd("tmux send-keys -t #{session}:#{target.tr(':', '.')} exit Enter")

        true
      rescue TmuxError
        false
      end

      # @return [Boolean] true if abort command was sent successfully (ESC key)
      def abort
        session = tmux_manager.find_claude_session
        return false unless session

        target = tmux_manager.find_claude_target(session)

        # Send ESC key to abort current Claude response
        send_cmd("tmux send-keys -t #{session}:#{target.tr(':', '.')} Escape")

        true
      rescue TmuxError
        false
      end

      # @return [Boolean] true if Claude session is available and active
      def session_active?
        session = tmux_manager.find_claude_session
        return false unless session

        target = tmux_manager.find_claude_target(session)

        # Check if the target pane has a Claude process running
        window_pane = target.tr(":", ".")
        result = tmux_manager.run_command("tmux list-panes -t #{session}:#{window_pane} -F '\#{pane_current_command}'")
        result.success? && result.out.strip.match?(/claude/i)
      rescue SystemCallError
        false
      end

      private

      def send_cmd(command)
        tmux_manager.run_command(command)
      end
    end
  end
end
