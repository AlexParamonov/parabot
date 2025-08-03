# frozen_string_literal: true

require_relative "../configuration"

module Parabot
  module CLI
    # Routes commands to appropriate handlers based on command type
    class CommandRouter
      def initialize(registry)
        @registry = registry
      end

      def find_builtin_command(args)
        # Get all registered command names from the registry
        result = @registry.get([])
        node = result.instance_variable_get(:@node)
        children = node.instance_variable_get(:@children).keys
        aliases = node.instance_variable_get(:@aliases).keys
        builtin_commands = children + aliases

        args.find { |arg| builtin_commands.include?(arg) }
      end

      def find_custom_command(args)
        custom_commands = Configuration.current.custom_commands
        args.find { |arg| custom_commands.key?(arg) || custom_commands.key?(arg.to_sym) }
      end

      def route_command(args, parser)
        # First, extract options to get project_root before any configuration access
        options = parser.extract_options(args)

        # Now identify if we have known builtin commands anywhere in args
        builtin_command = find_builtin_command(args)

        # Load configuration with proper project root early (skip for init command and help)
        unless builtin_command == "init" || parser.help_requested?(args)
          CLI.ensure_configuration_loaded(options[:config], options[:project_root])
        end

        if builtin_command
          handle_builtin_command(args, builtin_command, parser)
        elsif args.empty? || parser.only_options?(args)
          handle_help([], parser)
        elsif parser.help_requested?(args)
          handle_help(args, parser)
        else
          # Check for custom commands or treat as message
          custom_command = find_custom_command(args)
          if custom_command
            handle_custom_command(args, custom_command, parser)
          else
            handle_message(args, parser)
          end
        end
      end

      private

      def handle_builtin_command(args, command, parser)
        # Extract global options first
        options = parser.extract_options(args)

        # Remove global options, their values, and the command itself
        remaining_args = parser.remove_options_and_values(args, command)
        reordered_args = [command] + remaining_args

        {
          type: :builtin_command,
          args: reordered_args,
          options: options
        }
      end

      def handle_custom_command(args, command, parser)
        # Extract options and build message
        options = parser.extract_options(args)
        remaining_args = parser.remove_options_and_values(args, command)

        custom_commands = Configuration.current.custom_commands
        prompt = custom_commands[command] || custom_commands[command.to_sym]
        message = [prompt, remaining_args.join(" ")].reject(&:empty?).join(" ")

        {
          type: :custom_command,
          message: message,
          options: options
        }
      end

      def handle_message(args, parser)
        # Treat entire input as message
        options = parser.extract_options(args)
        message_parts = parser.remove_options_and_values(args, nil) # No command to remove
        message = message_parts.join(" ")

        {
          type: :message,
          message: message,
          options: options
        }
      end

      def handle_help(args, parser)
        options = parser.extract_options(args)
        {
          type: :help,
          args: args.empty? ? ["help"] : args,
          options: options
        }
      end
    end
  end
end