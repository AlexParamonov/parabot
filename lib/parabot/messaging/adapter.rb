# frozen_string_literal: true

module Parabot
  module Messaging
    # Base class for messaging adapters that can send messages to Claude
    # in different ways (tmux, direct API calls, etc.)
    class Adapter
      # @abstract
      # @param message [String] the message to send to Claude
      # @return [Boolean] true if message was sent successfully
      # @raise [NotImplementedError] if not implemented by subclass
      def send_message(message)
        raise NotImplementedError, "#{self.class} must implement #send_message"
      end

      # @abstract
      # @param system_prompt [String, nil] optional system prompt
      # @return [Boolean] true if Claude session was started successfully
      # @raise [NotImplementedError] if not implemented by subclass
      def start_session(system_prompt: nil)
        raise NotImplementedError, "#{self.class} must implement #start_session"
      end

      # @abstract
      # @return [Boolean] true if session was ended successfully
      # @raise [NotImplementedError] if not implemented by subclass
      def end_session
        raise NotImplementedError, "#{self.class} must implement #end_session"
      end

      # @abstract
      # @return [Boolean] true if abort command was sent successfully (usually ESC key)
      # @raise [NotImplementedError] if not implemented by subclass
      def abort
        raise NotImplementedError, "#{self.class} must implement #abort"
      end

      # @abstract
      # @return [Boolean] true if Claude session is available and active
      # @raise [NotImplementedError] if not implemented by subclass
      def session_active?
        raise NotImplementedError, "#{self.class} must implement #session_active?"
      end

      private

      def logger
        require "semantic_logger"
        SemanticLogger[self.class.name]
      end
    end
  end
end
