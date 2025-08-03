# frozen_string_literal: true

require "stringio"

RSpec.describe Parabot::Messaging::DryRunAdapter do
  let(:adapter) { described_class.new }

  describe "#send_message" do
    it "logs the message that would be sent" do
      output = capture_stdout do
        result = adapter.send_message("Hello Claude")
        expect(result).to be true
      end

      expect(output).to include("DRY RUN: Would send message to Claude:")
      expect(output).to include("Hello Claude")
    end

    it "handles multiline messages" do
      message = "Line 1\nLine 2\nLine 3"

      output = capture_stdout do
        result = adapter.send_message(message)
        expect(result).to be true
      end

      expect(output).to include("DRY RUN: Would send message to Claude:")
      expect(output).to include(message)
    end
  end

  describe "#start_session" do
    it "logs session start without system prompt" do
      output = capture_stdout do
        result = adapter.start_session
        expect(result).to be true
      end

      expect(output).to include("DRY RUN: Would start Claude session")
      expect(output).to include("DRY RUN: Would start without system prompt")
    end

    it "logs session start with system prompt" do
      prompt = "You are a helpful assistant"

      output = capture_stdout do
        result = adapter.start_session(system_prompt: prompt)
        expect(result).to be true
      end

      expect(output).to include("DRY RUN: Would start Claude session")
      expect(output).to include("DRY RUN: Would use system prompt: #{prompt}")
    end
  end

  describe "#end_session" do
    it "logs session end action" do
      output = capture_stdout do
        result = adapter.end_session
        expect(result).to be true
      end

      expect(output).to include("DRY RUN: Would end Claude session")
    end
  end

  describe "#abort" do
    it "logs abort action" do
      output = capture_stdout do
        result = adapter.abort
        expect(result).to be true
      end

      expect(output).to include("DRY RUN: Would send abort command (ESC key) to Claude")
    end
  end

  describe "#session_active?" do
    it "logs status check and returns true" do
      output = capture_stdout do
        result = adapter.session_active?
        expect(result).to be true
      end

      expect(output).to include("DRY RUN: Would check if Claude session is active")
    end
  end

  private

  def capture_stdout
    original_stdout = $stdout
    $stdout = StringIO.new
    yield
    $stdout.string
  ensure
    $stdout = original_stdout
  end
end
