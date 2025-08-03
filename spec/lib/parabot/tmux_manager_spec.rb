# frozen_string_literal: true

RSpec.describe Parabot::TmuxManager do
  # Helper to capture dry-run commands from stdout
  def capture_dry_run_commands
    commands = []
    allow($stdout).to receive(:puts) do |line|
      commands << line.gsub(/^DRY RUN: /, "") if line.start_with?("DRY RUN:")
    end
    yield
    commands
  end

  # Safety net: completely block all Open3.capture3 calls to prevent real tmux execution
  before do
    # Default behavior: block all real system calls with security error
    allow(Open3).to receive(:capture3) do |command|
      raise "SECURITY VIOLATION: Real system call blocked in tests: #{command}"
    end
  end

  describe "Claude session detection behavior" do
    context "when testing with dry-run mode" do
      it "executes correct tmux commands for session detection" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          commands = capture_dry_run_commands do
            result = manager.find_claude_session
            # Dry-run returns "claude" from built-in mock data
            expect(result).to eq("claude")
          end

          # Verify the correct command sequence is executed
          expect(commands).to include("tmux list-sessions")
        end
      end

      it "tests session name pattern matching with real parsing logic" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          # Test the actual parsing logic with custom mock data
          custom_output = "my-Claude-session: 1 window\nother: 2 windows\ndev: 1 window"
          allow(manager).to receive(:run_command).with("tmux list-sessions").and_return(
            OpenStruct.new(out: custom_output, success?: true)
          )

          result = manager.find_claude_session
          expect(result).to eq("my-Claude-session")
        end
      end
    end

    context "when testing Claude process detection" do
      it "verifies complete session and pane search workflow" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          # Test the full search workflow by controlling each step
          allow(manager).to receive(:list_sessions).and_return(%w[main dev])
          allow(manager).to receive(:list_panes).with("main").and_return(
            [{ index: "0", command: "bash" }, { index: "1", command: "claude" }]
          )
          allow(manager).to receive(:list_panes).with("dev").and_return(
            [{ index: "0", command: "bash" }, { index: "1", command: "vim" }]
          )

          result = manager.find_claude_session
          expect(result).to eq("main")
        end
      end
    end

    context "when testing error conditions" do
      it "handles tmux unavailability gracefully" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new

          # Test actual error handling by simulating system call failure
          allow(manager).to receive(:run_command).with("tmux list-sessions")
                                                 .and_raise(SystemCallError.new("tmux not available"))

          result = manager.find_claude_session
          expect(result).to be_nil
        end
      end

      it "returns nil when no Claude sessions or processes exist" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          # Test behavior when no Claude is found anywhere
          allow(manager).to receive(:list_sessions).and_return(%w[main dev])
          allow(manager).to receive(:list_panes).and_return(
            [{ index: "0", command: "bash" }, { index: "1", command: "vim" }]
          )

          result = manager.find_claude_session
          expect(result).to be_nil
        end
      end
    end
  end

  describe "Claude target detection behavior" do
    let(:session) { "claude" }

    context "when testing with dry-run mode" do
      it "executes correct tmux command sequence for target detection" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          commands = capture_dry_run_commands do
            result = manager.find_claude_target(session)
            # Dry-run returns "1:0" based on built-in mock data logic (finds claude window)
            expect(result).to eq("1:0")
          end

          # Verify the correct sequence of tmux commands are generated
          expect(commands.any? { |cmd| cmd.include?("display-message") && cmd.include?("window_index") }).to be true
          expect(commands.any? { |cmd| cmd.include?("list-panes") }).to be true
          expect(commands.any? { |cmd| cmd.include?("list-windows") }).to be true
        end
      end
    end

    context "when testing window search logic" do
      it "finds Claude in named window using real search logic" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          # Test the window search behavior with controlled helper method responses
          allow(manager).to receive(:current_window_index).with(session).and_return("0")
          allow(manager).to receive(:find_claude_pane_in_window).with(session, "0").and_return(nil)
          allow(manager).to receive(:list_windows).with(session).and_return(
            [{ index: "0", name: "main" }, { index: "1", name: "claude" }, { index: "2", name: "dev" }]
          )
          allow(manager).to receive(:find_claude_pane_in_window).with(session, "1").and_return("0")

          result = manager.find_claude_target(session)
          expect(result).to eq("1:0")
        end
      end

      it "tests pane search across multiple windows" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          # Test searching through windows when Claude isn't in current or named windows
          allow(manager).to receive(:current_window_index).with(session).and_return("0")
          allow(manager).to receive(:find_claude_pane_in_window).with(session, "0").and_return(nil)
          allow(manager).to receive(:list_windows).with(session).and_return(
            [{ index: "0", name: "main" }, { index: "1", name: "editor" }, { index: "2", name: "terminal" }]
          )
          allow(manager).to receive(:find_claude_pane_in_window).with(session, "1").and_return(nil)
          allow(manager).to receive(:find_claude_pane_in_window).with(session, "2").and_return("1")

          result = manager.find_claude_target(session)
          expect(result).to eq("2:1")
        end
      end
    end

    context "when testing fallback behavior" do
      it "defaults to current window first pane when Claude not found" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          # Test fallback behavior when no Claude processes are found
          allow(manager).to receive(:current_window_index).with(session).and_return("2")
          allow(manager).to receive(:find_claude_pane_in_window).and_return(nil)
          allow(manager).to receive(:list_windows).and_return([])

          result = manager.find_claude_target(session)
          expect(result).to eq("2:0")
        end
      end

      it "handles errors gracefully and returns default target" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new

          # Test error handling when tmux commands fail
          allow(manager).to receive(:run_command).and_raise(SystemCallError.new("tmux error"))

          result = manager.find_claude_target(session)
          expect(result).to eq("0:0")
        end
      end
    end
  end

  describe "message sending behavior" do
    let(:message) { "Test message for Claude" }

    context "when testing with dry-run mode" do
      it "executes complete message sending command sequence" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          commands = capture_dry_run_commands do
            result = manager.send_to_claude(message)
            expect(result).to be true
          end

          # Verify the complete tmux command sequence is generated
          send_key_commands = commands.select { |cmd| cmd.include?("send-keys") }
          expect(send_key_commands.length).to be >= 4 # Escape, message, Enter, Enter

          # Verify message is properly shell-escaped in the command
          message_command = send_key_commands.find { |cmd| cmd.include?(message.shellescape) }
          expect(message_command).not_to be_nil

          # Verify session detection commands are also executed
          expect(commands).to include("tmux list-sessions")
        end
      end

      it "properly handles special characters and shell escaping" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)
          dangerous_message = "Test with 'quotes' and $variables and `backticks`"

          commands = capture_dry_run_commands do
            result = manager.send_to_claude(dangerous_message)
            expect(result).to be true
          end

          # Verify message is properly shell-escaped
          escaped_message = dangerous_message.shellescape
          message_command = commands.find { |cmd| cmd.include?(escaped_message) }
          expect(message_command).not_to be_nil

          # Verify no unescaped dangerous characters leak into commands
          commands.each do |cmd|
            expect(cmd).not_to include("`") unless cmd.include?(escaped_message)
            expect(cmd).not_to include("$variables") unless cmd.include?(escaped_message)
          end
        end
      end
    end

    context "when testing error conditions" do
      it "raises appropriate error when no Claude session is found" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          # Test error handling when session detection fails
          allow(manager).to receive(:find_claude_session).and_return(nil)

          expect do
            manager.send_to_claude(message)
          end.to raise_error(Parabot::TmuxError, /No tmux session with Claude found/)
        end
      end

      it "raises appropriate error when tmux commands fail" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new

          # Test error handling when tmux operations fail
          allow(manager).to receive(:find_claude_session).and_return("claude")
          allow(manager).to receive(:find_claude_target).with("claude").and_return("0:0")
          allow(manager).to receive(:run_command).with(/send-keys/)
                                                 .and_raise(SystemCallError.new("tmux send-keys failed"))

          expect do
            manager.send_to_claude(message)
          end.to raise_error(Parabot::TmuxError, /Failed to send message to Claude/)
        end
      end
    end
  end

  describe "Claude session creation behavior" do
    context "when testing with dry-run mode" do
      it "executes complete session creation command sequence" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          commands = capture_dry_run_commands do
            result = manager.start_claude_session
            expect(result).to be true
          end

          # Verify the complete tmux command sequence for pane creation
          expect(commands.any? { |cmd| cmd.include?("display-message") && cmd.include?("session_name") }).to be true
          expect(commands.any? { |cmd| cmd.include?("split-window -h -l 30%") }).to be true
          expect(commands.any? { |cmd| cmd.include?("display-message") && cmd.include?("pane_index") }).to be true
          expect(commands.any? { |cmd| cmd.include?("select-pane") && cmd.include?("-T claude") }).to be true
          expect(commands.any? { |cmd| cmd.include?("send-keys") && cmd.include?("claude") }).to be true
          expect(commands.any? { |cmd| cmd.include?("select-pane -R") }).to be true
        end
      end

      it "properly handles system prompt in command construction" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)
          system_prompt = "You are a helpful TDD assistant"

          commands = capture_dry_run_commands do
            result = manager.start_claude_session(system_prompt: system_prompt)
            expect(result).to be true
          end

          # Verify system prompt is properly included and escaped in the claude command
          claude_command = commands.find { |cmd| cmd.include?("send-keys") && cmd.include?("claude") && cmd.include?("--system-prompt") }
          expect(claude_command).not_to be_nil
          expect(claude_command).to include("--system-prompt")

          # Verify key parts of the system prompt are present
          expect(claude_command).to include("You")
          expect(claude_command).to include("helpful")
          expect(claude_command).to include("TDD")
          expect(claude_command).to include("assistant")
        end
      end
    end

    context "when testing error conditions" do
      it "raises appropriate error when not in tmux session" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          # Test error handling when session validation fails
          allow(manager).to receive(:current_session_name).and_return(nil)

          expect do
            manager.start_claude_session
          end.to raise_error(Parabot::TmuxError, /Not in a tmux session/)
        end
      end

      it "raises appropriate error when pane creation fails" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new

          # Test error handling when tmux commands fail
          allow(manager).to receive(:current_session_name).and_return("current-session")
          allow(manager).to receive(:run_command).with(/split-window/).and_return(
            OpenStruct.new(success?: false, err: "pane creation failed")
          )

          expect do
            manager.start_claude_session
          end.to raise_error(Parabot::TmuxError, /Failed to create tmux pane/)
        end
      end
    end
  end

  describe "session listing behavior" do
    context "when testing with dry-run mode" do
      it "executes correct tmux command and parses built-in mock data" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          commands = capture_dry_run_commands do
            result = manager.list_sessions
            # Dry-run returns ["main", "claude"] from built-in mock data
            expect(result).to eq(%w[main claude])
          end

          # Verify the correct tmux command was executed
          expect(commands).to include("tmux list-sessions")
        end
      end

      it "tests session parsing logic with complex session names" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          # Test the actual parsing logic with realistic tmux output
          complex_output = "claude-main: 5 windows (created Mon Jan 1 12:00:00 2024)\ntest-session: 1 window\nmy-dev-env: 3 windows"
          allow(manager).to receive(:run_command).with("tmux list-sessions").and_return(
            OpenStruct.new(out: complex_output, success?: true)
          )

          result = manager.list_sessions
          expect(result).to eq(%w[claude-main test-session my-dev-env])
        end
      end
    end

    context "when testing error conditions" do
      it "returns empty array when no sessions exist" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          # Test behavior when tmux has no sessions
          allow(manager).to receive(:run_command).with("tmux list-sessions").and_return(
            OpenStruct.new(out: "", success?: false, err: "no sessions")
          )

          result = manager.list_sessions
          expect(result).to eq([])
        end
      end

      it "handles tmux command failure gracefully" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new

          # Test error handling when tmux is unavailable
          allow(manager).to receive(:run_command).and_raise(SystemCallError.new("tmux not found"))

          result = manager.list_sessions
          expect(result).to eq([])
        end
      end
    end
  end

  describe "integration with messaging adapters" do
    context "when testing TmuxAdapter integration" do
      it "works end-to-end with TmuxAdapter in dry-run mode" do
        with_thread_safe_test_environment do |_temp_dir|
          dry_run_adapter = Parabot::Messaging::TmuxAdapter.new(dry_run: true)

          # Capture the actual tmux commands that would be executed
          commands = capture_dry_run_commands do
            result = dry_run_adapter.send_message("test message")
            expect(result).to be true
          end

          # Verify that real tmux commands are generated through the adapter
          expect(commands.any? { |cmd| cmd.include?("tmux list-sessions") }).to be true
          expect(commands.any? { |cmd| cmd.include?("send-keys") }).to be true
        end
      end

      it "verifies session creation through TmuxAdapter" do
        with_thread_safe_test_environment do |_temp_dir|
          dry_run_adapter = Parabot::Messaging::TmuxAdapter.new(dry_run: true)

          commands = capture_dry_run_commands do
            result = dry_run_adapter.start_session(system_prompt: "Test assistant")
            expect(result).to be true
          end

          # Verify complete session creation command sequence through adapter
          expect(commands.any? { |cmd| cmd.include?("split-window") }).to be true
          expect(commands.any? { |cmd| cmd.include?("send-keys") && cmd.include?("claude") }).to be true
        end
      end

      it "tests the tmux commands that would be used for session activity checking" do
        with_thread_safe_test_environment do |_temp_dir|
          manager = described_class.new(dry_run: true)

          # Test the individual components that TmuxAdapter would use
          commands = capture_dry_run_commands do
            session = manager.find_claude_session
            expect(session).to eq("claude")

            target = manager.find_claude_target(session)
            expect(target).to eq("1:0")
          end

          # Verify the tmux commands that would be executed for session detection
          expect(commands.any? { |cmd| cmd.include?("list-sessions") }).to be true
          expect(commands.any? { |cmd| cmd.include?("list-windows") }).to be true
          expect(commands.any? { |cmd| cmd.include?("list-panes") }).to be true
        end
      end
    end

    context "when comparing with DryRunAdapter" do
      it "preserves original DryRunAdapter behavior for comparison" do
        with_thread_safe_test_environment do |_temp_dir|
          dry_run_adapter = Parabot::Messaging::DryRunAdapter.new

          # Should output what would be done without real tmux calls
          expect { dry_run_adapter.send_message("test message") }.to output(/DRY RUN: Would send message to Claude/).to_stdout

          result = dry_run_adapter.send_message("test message")
          expect(result).to be true
        end
      end
    end
  end
end
