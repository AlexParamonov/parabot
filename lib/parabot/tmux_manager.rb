# frozen_string_literal: true

require "open3"
require "ostruct"
require "shellwords"
require_relative "dry_run_logging"

module Parabot
  class TmuxManager
    include DryRunLogging

    def initialize(dry_run: false)
      @dry_run = dry_run
    end

    def find_claude_session
      # First try to find by name pattern
      sessions = list_sessions
      claude_session = sessions.find { |session| session.match?(/claude/i) }
      return claude_session if claude_session

      # Then check for Claude processes in any session
      sessions.each do |session|
        panes = list_panes(session)
        claude_pane = panes.find { |pane| pane[:command].match?(/claude/i) }
        return session if claude_pane
      end

      nil
    rescue SystemCallError
      nil
    end

    def find_claude_target(session)
      # First check current window for Claude
      current_window = current_window_index(session)
      claude_pane = find_claude_pane_in_window(session, current_window)
      return "#{current_window}:#{claude_pane}" if claude_pane

      # Check for window named claude
      windows = list_windows(session)
      claude_window = windows.find { |w| w[:name].match?(/claude/i) }

      if claude_window
        claude_pane = find_claude_pane_in_window(session, claude_window[:index])
        return "#{claude_window[:index]}:#{claude_pane || 0}"
      end

      # Check all windows for Claude process
      windows.each do |window|
        next if window[:index] == current_window

        claude_pane = find_claude_pane_in_window(session, window[:index])
        return "#{window[:index]}:#{claude_pane}" if claude_pane
      end

      # Default to current window, first pane
      "#{current_window}:0"
    rescue SystemCallError
      "0:0"
    end

    def send_to_claude(message)
      session = find_claude_session
      raise TmuxError, "No tmux session with Claude found" unless session

      target = find_claude_target(session)
      logger.info("Found Claude in session '#{session}', target '#{target}'")

      # Send the message
      logger.info("Sending message to Claude...")
      send_keys(session, target, "Escape")
      wait_for_claude(0.1)
      send_keys(session, target, message)
      wait_for_claude(0.2)
      send_keys(session, target, "Enter")
      wait_for_claude(0.1)
      send_keys(session, target, "Enter")

      logger.info("Message sent successfully")
      true
    rescue SystemCallError => e
      raise TmuxError, "Failed to send message to Claude: #{e.message}"
    end

    def start_claude_session(system_prompt: nil)
      current_session = current_session_name
      raise TmuxError, "Not in a tmux session. Please run this command from within tmux." unless current_session

      logger.info("Creating vertical pane (30% width)...")

      # Create vertical pane on the left (30% of screen)
      result = run_command("tmux split-window -h -l 30% -c '#{Dir.pwd}' -b")
      raise TmuxError, "Failed to create tmux pane" unless result.success?

      # Get the newly created pane
      new_pane = run_command('tmux display-message -p \'#{pane_index}\'').out.strip

      # Rename the pane for easier identification
      run_command("tmux select-pane -t #{new_pane} -T claude")

      # Start claude with system prompt if provided
      claude_command = if system_prompt
                         escaped_prompt = system_prompt.shellescape
                         "claude --system-prompt #{escaped_prompt}"
                       else
                         "claude"
                       end

      # Send keys to start claude (let tmux use current context like shell version)
      run_command("tmux send-keys -t #{new_pane} #{claude_command.shellescape} Enter")

      # Switch back to original pane
      run_command("tmux select-pane -R")

      logger.info("Claude session started in pane #{new_pane}")
      logger.info("Use 'Ctrl-B + arrow keys' to navigate between panes")
      true
    rescue SystemCallError => e
      raise TmuxError, "Failed to start Claude session: #{e.message}"
    end

    def list_sessions
      result = run_command("tmux list-sessions")
      return [] unless result.success?

      result.out.lines.map do |line|
        line.split(":").first.strip
      end
    rescue SystemCallError
      []
    end

    private

    def dry_run?
      !!@dry_run
    end

    def current_session_name
      result = run_command('tmux display-message -p \'#{session_name}\'')
      result.success? ? result.out.strip : nil
    rescue SystemCallError
      nil
    end

    def current_window_index(session)
      command = "tmux display-message -t " + session + ' -p \'#{window_index}\''
      result = run_command(command)
      result.success? ? result.out.strip : "0"
    rescue SystemCallError
      "0"
    end

    def list_panes(session)
      command = "tmux list-panes -t " + session + ' -F \'#{pane_index}:#{pane_current_command}\''
      result = run_command(command)
      return [] unless result.success?

      result.out.lines.map do |line|
        index, command = line.strip.split(":", 2)
        { index: index, command: command }
      end
    rescue SystemCallError
      []
    end

    def list_windows(session)
      command = "tmux list-windows -t " + session + ' -F \'#{window_index}:#{window_name}\''
      result = run_command(command)
      return [] unless result.success?

      result.out.lines.map do |line|
        index, name = line.strip.split(":", 2)
        { index: index, name: name }
      end
    rescue SystemCallError
      []
    end

    def find_claude_pane_in_window(session, window)
      command = "tmux list-panes -t " + session + ":" + window + ' -F \'#{pane_index}:#{pane_current_command}\''
      panes = run_command(command)
      return nil unless panes.success?

      claude_pane = panes.out.lines.find { |line| line.match?(/claude/i) }
      claude_pane&.split(":")&.first
    rescue SystemCallError
      nil
    end

    def send_keys(session, target, keys)
      # Convert window:pane format to window.pane format for tmux
      target_formatted = target.include?(":") ? target.tr(":", ".") : target
      run_command("tmux send-keys -t #{session}:#{target_formatted} #{keys.shellescape}")
    end

    def wait_for_claude(seconds)
      sleep(seconds) unless dry_run?
    end

    def run_command(command)
      if dry_run?
        dry_run_log(command)
        # Return realistic mock output based on command type
        mock_output = case command
                      when /list-sessions/
                        "main: 1 windows (created Mon Jan  1 12:00:00 2024)\nclaude: 1 windows (created Mon Jan  1 12:00:00 2024)"
                      when /display-message.*session_name/
                        "main"
                      when /display-message.*pane_index/
                        "1"
                      when /display-message.*window_index/
                        "0"
                      when /list-panes.*pane_index:pane_current_command/
                        "0:bash\n1:claude"
                      when /list-windows/
                        "0: main* (1 panes) [80x24] [layout active]\n1: claude- (1 panes) [80x24]"
                      else
                        ""
                      end

        OpenStruct.new(
          out: mock_output,
          err: "",
          success?: true,
          exit_status: 0
        )
      else
        stdout, stderr, status = Open3.capture3(command)
        OpenStruct.new(
          out: stdout,
          err: stderr,
          success?: status.success?,
          exit_status: status.exitstatus
        )
      end
    end

    def logger
      require "semantic_logger"
      SemanticLogger[self.class.name]
    end
  end
end
