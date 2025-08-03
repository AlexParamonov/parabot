# frozen_string_literal: true

module TmuxHelpers
  def mock_successful_tmux(tmux_manager)
    allow(tmux_manager).to receive(:find_claude_target).with("claude").and_return("0:0")
    allow(tmux_manager).to receive_messages(find_claude_session: "claude", send_to_claude: true, list_sessions: %w[claude main dev], start_claude_session: true)
  end

  def mock_no_claude_session(tmux_manager)
    allow(tmux_manager).to receive(:send_to_claude)
      .and_raise(Parabot::TmuxError, "No tmux session with Claude found")
    allow(tmux_manager).to receive_messages(find_claude_session: nil, list_sessions: %w[main dev])
  end

  def mock_tmux_not_available(tmux_manager)
    allow(tmux_manager).to receive(:find_claude_session)
      .and_raise(Parabot::TmuxError, "tmux is not installed or not in PATH")
    allow(tmux_manager).to receive(:send_to_claude)
      .and_raise(Parabot::TmuxError, "tmux is not installed or not in PATH")
    allow(tmux_manager).to receive(:list_sessions)
      .and_raise(Parabot::TmuxError, "tmux is not installed or not in PATH")
  end

  def mock_tmux_session_creation_failure(tmux_manager)
    allow(tmux_manager).to receive(:start_claude_session)
      .and_raise(Parabot::TmuxError, "Failed to create tmux pane")
  end

  def mock_tmux_with_multiple_sessions(tmux_manager)
    sessions = %w[claude-main claude-dev other-session test]
    allow(tmux_manager).to receive(:find_claude_target).with("claude-main").and_return("1:2")
    allow(tmux_manager).to receive_messages(list_sessions: sessions, find_claude_session: "claude-main", send_to_claude: true)
  end

  def expect_tmux_message_sent(tmux_manager, expected_message)
    expect(tmux_manager).to receive(:send_to_claude).with(expected_message).and_return(true)
  end

  def expect_no_tmux_interaction(tmux_manager)
    expect(tmux_manager).not_to receive(:send_to_claude)
    expect(tmux_manager).not_to receive(:start_claude_session)
  end

  def capture_tmux_messages(tmux_manager)
    messages = []
    allow(tmux_manager).to receive(:send_to_claude) do |message|
      messages << message
      true
    end
    messages
  end

  # Session state helpers
  def with_current_tmux_session(&block)
    with_env("TMUX" => "tmux-socket,12345,0", &block)
  end

  def with_no_tmux_session(&block)
    with_env("TMUX" => nil, &block)
  end

  # Mock tmux command responses
  def mock_tmux_list_sessions_response(sessions_data)
    sessions_data.map { |name, windows| "#{name}: #{windows} windows" }.join("\n")
  end

  def mock_tmux_list_panes_response(panes_data)
    panes_data.map { |index, command| "#{index}:#{command}" }.join("\n")
  end

  def mock_tmux_list_windows_response(windows_data)
    windows_data.map { |index, name| "#{index}:#{name}" }.join("\n")
  end
end
