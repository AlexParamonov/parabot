# frozen_string_literal: true

require_relative "../../../lib/parabot/messaging/tmux_adapter"
require_relative "../../support/command_helpers"

RSpec.describe Parabot::Messaging::TmuxAdapter do
  include CommandHelpers

  let(:adapter) { described_class.new }
  let(:tmux_manager) { double("TmuxManager") }

  # Helper to create command result objects
  def mock_command_result(out: "", err: "", success: true)
    OpenStruct.new(
      out: out,
      err: err,
      success?: success,
      exit_status: success ? 0 : 1
    )
  end

  # Shared context for mocked tests
  shared_context "mocked tmux manager" do
    before do
      allow(Parabot::TmuxManager).to receive(:new).and_return(tmux_manager)
    end
  end

  # Shared context for dry-run tests (no mocking)
  shared_context "dry-run mode" do
    let(:dry_run_adapter) { described_class.new(dry_run: true) }

    # Temporarily make run_command public for testing the private method call issue
    before do
      Parabot::TmuxManager.class_eval do
        public :run_command
      end
    end

    after do
      Parabot::TmuxManager.class_eval do
        private :run_command
      end
    end
  end

  # Simple delegation tests - keep mocked since they're just pass-through
  describe "#send_message" do
    include_context "mocked tmux manager"

    it "delegates to tmux_manager.send_to_claude" do
      message = "Hello Claude"
      expect(tmux_manager).to receive(:send_to_claude).with(message).and_return(true)

      result = adapter.send_message(message)
      expect(result).to be true
    end
  end

  describe "#start_session" do
    include_context "mocked tmux manager"

    it "delegates to tmux_manager.start_claude_session without system prompt" do
      expect(tmux_manager).to receive(:start_claude_session).with(system_prompt: nil).and_return(true)

      result = adapter.start_session
      expect(result).to be true
    end

    it "delegates to tmux_manager.start_claude_session with system prompt" do
      prompt = "You are a helpful assistant"
      expect(tmux_manager).to receive(:start_claude_session).with(system_prompt: prompt).and_return(true)

      result = adapter.start_session(system_prompt: prompt)
      expect(result).to be true
    end
  end

  describe "#session_active?" do
    context "with mocked tmux manager" do
      include_context "mocked tmux manager"

      it "returns true when Claude session is found and running" do
        allow(tmux_manager).to receive(:find_claude_session).and_return("session1")
        allow(tmux_manager).to receive(:find_claude_target).with("session1").and_return("0:1")

        # Allow mocking private method for testing
        allow(tmux_manager).to receive(:run_command).and_return(
          mock_command_result(out: "claude", success: true)
        )

        expect(adapter.session_active?).to be true
      end

      it "returns false when no Claude session is found" do
        allow(tmux_manager).to receive(:find_claude_session).and_return(nil)

        expect(adapter.session_active?).to be false
      end

      it "returns false when command execution fails" do
        allow(tmux_manager).to receive(:find_claude_session).and_return("session1")
        allow(tmux_manager).to receive(:find_claude_target).and_return("0:1")

        exit_error = SystemCallError.new("test")
        allow(tmux_manager).to receive(:run_command).and_raise(exit_error)

        expect(adapter.session_active?).to be false
      end
    end
  end

  describe "#end_session" do
    context "with mocked tmux manager" do
      include_context "mocked tmux manager"

      it "sends exit commands to claude session" do
        allow(tmux_manager).to receive(:find_claude_session).and_return("session1")
        allow(tmux_manager).to receive(:find_claude_target).with("session1").and_return("0:1")

        # Allow mocking private method for testing
        allow(tmux_manager).to receive(:run_command).and_return(
          mock_command_result(success: true)
        )
        allow(adapter).to receive(:sleep)

        result = adapter.end_session
        expect(result).to be true

        # Verify the commands were called
        expect(tmux_manager).to have_received(:run_command).with("tmux send-keys -t session1:0.1 C-c")
        expect(tmux_manager).to have_received(:run_command).with("tmux send-keys -t session1:0.1 exit Enter")
      end

      it "returns false when no session is found" do
        allow(tmux_manager).to receive(:find_claude_session).and_return(nil)

        result = adapter.end_session
        expect(result).to be false
      end
    end
  end

  describe "#abort" do
    context "with mocked tmux manager" do
      include_context "mocked tmux manager"

      it "sends ESC key to claude session" do
        allow(tmux_manager).to receive(:find_claude_session).and_return("session1")
        allow(tmux_manager).to receive(:find_claude_target).with("session1").and_return("0:1")

        # Allow mocking private method for testing
        allow(tmux_manager).to receive(:run_command).and_return(
          mock_command_result(success: true)
        )

        result = adapter.abort
        expect(result).to be true

        # Verify the ESC command was called
        expect(tmux_manager).to have_received(:run_command).with("tmux send-keys -t session1:0.1 Escape")
      end

      it "returns false when no session is found" do
        allow(tmux_manager).to receive(:find_claude_session).and_return(nil)

        result = adapter.abort
        expect(result).to be false
      end
    end
  end
end
