# frozen_string_literal: true

module Parabot
  module Commands
    class Message < Base
      desc "Send a message to Claude"

      argument :message, required: true, desc: "Message to send to Claude"

      def call(message:, **options)
        init(**options)

        @message = message

        send_message(message)
      rescue TmuxError => e
        logger.error("Failed to send message: #{e.message}")
        raise
      rescue StandardError => e
        handle_unexpected_error(e)
        raise
      end
    end
  end
end
