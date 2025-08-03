# frozen_string_literal: true

RSpec.describe Parabot::Messaging::AdapterFactory do
  describe ".create" do
    context "when creating adapters" do
      it "creates TmuxAdapter for :tmux type" do
        adapter = described_class.create(:tmux)
        expect(adapter).to be_a(Parabot::Messaging::TmuxAdapter)
      end

      it "creates DryRunAdapter for :dry_run type" do
        adapter = described_class.create(:dry_run)
        expect(adapter).to be_a(Parabot::Messaging::DryRunAdapter)
      end

      it "defaults to tmux adapter when no type specified" do
        adapter = described_class.create
        expect(adapter).to be_a(Parabot::Messaging::TmuxAdapter)
      end
    end

    context "when passing keyword arguments" do
      it "passes dry_run flag to TmuxAdapter" do
        # Create TmuxAdapter with dry_run: true
        adapter = described_class.create(:tmux, dry_run: true)
        expect(adapter).to be_a(Parabot::Messaging::TmuxAdapter)

        # Verify the adapter is configured for dry run by checking its tmux_manager
        expect(adapter.tmux_manager.instance_variable_get(:@dry_run)).to be true
      end

      it "accepts arbitrary keyword arguments for DryRunAdapter" do
        # DryRunAdapter accepts any kwargs and ignores them
        expect do
          adapter = described_class.create(:dry_run, arbitrary_option: true, another_option: "value")
          expect(adapter).to be_a(Parabot::Messaging::DryRunAdapter)
        end.not_to raise_error
      end
    end

    context "when verifying adapter functionality" do
      it "creates functional TmuxAdapter that responds to adapter interface" do
        adapter = described_class.create(:tmux, dry_run: true)

        # Verify it implements the adapter interface
        expect(adapter).to respond_to(:send_message)
        expect(adapter).to respond_to(:start_session)
        expect(adapter).to respond_to(:end_session)
        expect(adapter).to respond_to(:abort)
        expect(adapter).to respond_to(:session_active?)
      end

      it "creates functional DryRunAdapter with expected dry-run behavior" do
        adapter = described_class.create(:dry_run)

        # Test dry-run behavior by capturing output
        expect do
          result = adapter.send_message("Test message")
          expect(result).to be true
        end.to output(/DRY RUN: Would send message to Claude/).to_stdout

        expect do
          result = adapter.start_session(system_prompt: "Test prompt")
          expect(result).to be true
        end.to output(/DRY RUN: Would start Claude session/).to_stdout

        expect do
          result = adapter.session_active?
          expect(result).to be true
        end.to output(/DRY RUN: Would check if Claude session is active/).to_stdout
      end

      it "creates adapters that can be used interchangeably" do
        tmux_adapter = described_class.create(:tmux, dry_run: true)
        dry_run_adapter = described_class.create(:dry_run)

        # Both adapters should respond to the same interface
        adapter_methods = %i[send_message start_session end_session abort session_active?]

        adapter_methods.each do |method|
          expect(tmux_adapter).to respond_to(method)
          expect(dry_run_adapter).to respond_to(method)
        end

        # Both should return boolean values for these methods when called with dry-run
        expect([true, false]).to include(dry_run_adapter.session_active?)
        expect([true, false]).to include(dry_run_adapter.start_session)
      end
    end

    context "when handling errors" do
      it "raises ArgumentError for unknown adapter type" do
        expect do
          described_class.create(:unknown)
        end.to raise_error(ArgumentError, /Unsupported adapter type: unknown/)
      end

      it "includes available adapter types in error message" do
        expect do
          described_class.create(:invalid)
        end.to raise_error(ArgumentError, /Available types: \[:tmux, :dry_run\]/)
      end

      it "provides helpful error message for nil adapter type" do
        expect do
          described_class.create(nil)
        end.to raise_error(ArgumentError, /Unsupported adapter type: /)
      end
    end
  end

  describe ".available_types" do
    it "returns array of available adapter types" do
      types = described_class.available_types
      expect(types).to contain_exactly(:tmux, :dry_run)
    end

    it "returns consistent types between available_types and actual creation" do
      available_types = described_class.available_types

      # Verify we can actually create each available type
      available_types.each do |type|
        expect do
          adapter = described_class.create(type)
          expect(adapter).to be_a(Parabot::Messaging::Adapter)
        end.not_to raise_error
      end
    end
  end
end
