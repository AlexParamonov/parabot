# frozen_string_literal: true

module Parabot
  module Commands
    class CustomCommands < Base
      desc "List available custom commands"

      def call(**)
        return if handle_dry_run("Would list custom commands")

        display_custom_commands
      rescue ConfigurationError => e
        handle_configuration_error(e)
      rescue StandardError => e
        handle_unexpected_error(e)
      end

      private

      def display_custom_commands
        logger.info("Loading and validating custom commands...")
        custom_commands = config.custom_commands

        if custom_commands.any?
          show_commands(custom_commands)
        else
          show_no_commands_message
        end
      end

      def show_commands(custom_commands)
        puts "Available custom commands:"
        custom_commands.each do |command, description|
          puts "  #{command.to_s.ljust(15)} - #{truncated_description(description)}"
        end
        puts
        logger.info("Found #{custom_commands.size} custom commands")
      end

      def truncated_description(description)
        description.length > 60 ? "#{description[0..60]}..." : description
      end

      def show_no_commands_message
        logger.error("No custom commands found in configuration")
        puts "No custom commands configured."
        puts "Add commands to your .parabot.yml file under the 'commands:' section."
        exit(1)
      end

      def handle_configuration_error(error)
        logger.error("Configuration error: #{error.message}")
        exit(1)
      end

      def handle_unexpected_error(error)
        logger.error("Unexpected error: #{error.message}")
        logger.debug(error.backtrace.join("\n")) if options[:verbose]
        exit(1)
      end
    end
  end
end
