# frozen_string_literal: true

require_relative "tmux_adapter"
require_relative "dry_run_adapter"

module Parabot
  module Messaging
    # Factory class to create appropriate messaging adapters
    class AdapterFactory
      # Available adapter types
      ADAPTERS = {
        tmux: TmuxAdapter,
        dry_run: DryRunAdapter
      }.freeze

      # @param type [Symbol] the type of adapter to create (:tmux, :dry_run)
      # @param kwargs [Hash] additional keyword arguments to pass to the adapter constructor
      # @return [Messaging::Adapter] an instance of the requested adapter
      # @raise [ArgumentError] if adapter type is not supported
      def self.create(type = :tmux, **kwargs)
        adapter_class = ADAPTERS[type]
        raise ArgumentError, "Unsupported adapter type: #{type}. Available types: #{ADAPTERS.keys}" unless adapter_class

        adapter_class.new(**kwargs)
      end

      # @return [Array<Symbol>] list of available adapter types
      def self.available_types
        ADAPTERS.keys
      end
    end
  end
end
