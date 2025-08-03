# frozen_string_literal: true

require "dry/cli"
require_relative "commands"
require_relative "configuration"
require_relative "logging_setup"
require_relative "cli/argument_parser"
require_relative "cli/command_router"

module Parabot
  module CLI
    module Commands
      extend Dry::CLI::Registry

      register "commands", Parabot::Commands::CustomCommands
      register "doctor", Parabot::Commands::Doctor
      register "init", Parabot::Commands::Init
      register "message", Parabot::Commands::Message, aliases: ["m"]
      register "start", Parabot::Commands::Start, aliases: ["s"]
      register "test", Parabot::Commands::Test, aliases: ["t"]
      register "version", Parabot::Commands::Version, aliases: ["-v", "--version"]
    end

    def self.start(args)
      parser = ArgumentParser.new
      router = CommandRouter.new(Commands)
      result = router.route_command(args, parser) # Configuration is already loaded in route_command

      args_with_options =
        case result[:type]
        when :builtin_command
          build_args_with_options(result[:args], result[:options])
        when :custom_command, :message
          build_args_with_options(["message", result[:message]], result[:options])
        when :help
          result[:args]
        end

      execute_builtin_command(args_with_options)
    end

    def self.ensure_configuration_loaded(config_file = nil, project_root = nil)
      return if Configuration.instance_variable_get(:@instance)

      Configuration.load(config_file, project_root)
      LoggingSetup.setup_with_config(Configuration.current)
    end

    def self.build_args_with_options(args, options)
      result = args.dup

      # Add global options back to args for dry-cli
      result << "--dry-run" if options[:dry_run]
      result << "--force" if options[:force]
      result += ["--config", options[:config]] if options[:config]
      result += ["--language", options[:language]] if options[:language]
      result += ["--timeout", options[:timeout].to_s] if options[:timeout]
      result += ["--project-root", options[:project_root]] if options[:project_root]

      result
    end

    # Simplified CLI that delegates to separate components
    # This maintains backward compatibility while improving architecture

    def self.execute_builtin_command(args)
      cli = Dry::CLI.new(Commands)
      cli.call(arguments: args)
    end
  end
end
