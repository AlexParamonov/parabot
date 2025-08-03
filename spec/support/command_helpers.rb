# frozen_string_literal: true

module CommandHelpers
  # Avoid using SystemExit directly in tests to prevent actual exits
  class SystemExitWrapper < StandardError
    def initialize(message, backtrace: nil)
      super(message)
      set_backtrace(backtrace) if backtrace
    end
  end

  # Command execution helpers
  def run_command(command_class, args = [], options = {})
    command = command_class.new

    # Set up mocks and stubs based on options
    setup_command_environment(command, options)

    begin
      if command.respond_to?(:call)
        # Dry::CLI style command
        parsed_args = parse_command_args(command_class, args)
        command.call(**parsed_args)
      else
        # Custom command interface
        command.execute(args, options)
      end
    rescue SystemExit => e
      CommandResult.new(success: e.status == 0, exit_code: e.status, error: nil)
    rescue StandardError => e
      CommandResult.new(success: false, exit_code: 1, error: e)
    end
  end

  def run_cli_command(args = [], out: StringIO.new)
    # Temporarily redirect stdout/stderr to capture output
    original_stdout = $stdout
    original_stderr = $stderr

    begin
      $stdout = out
      $stderr = out

      Parabot::CLI.start(args)
    rescue SystemExit => e
      raise SystemExitWrapper.new(e.message, backtrace: e.backtrace)
    ensure
      $stdout = original_stdout
      $stderr = original_stderr
    end
  end

  def dry_run_cli_command(args = [], out: StringIO.new)
    args = args.dup
    args << "--dry-run" unless args.include?("--dry-run")
    run_cli_command(args, out: out)
  end

  def dry_run_of(text)
    "DRY RUN: #{text}"
  end

  # Helper for testing help commands that exit with help output
  def expect_help_output(args, messages = [], project_root: nil)
    args += ["--project-root", project_root] if project_root
    args << "--dry-run" unless args.include?("--dry-run")

    console_output = StringIO.new
    
    expect do
      run_cli_command(args, out: console_output)
    end.to raise_error(CommandHelpers::SystemExitWrapper)
    
    expect(console_output.string).to include(*messages)
  end

  def expect_dry_run_output(args, messages = [], exclude: [], logs: [], project_root: nil, config: ".parabot.yml", expect_error: nil, with_message: nil, expect_exit: nil)
    args += ["--project-root", project_root] if project_root
    args += ["--config", config] if config

    console_output = StringIO.new
    result = nil

    if expect_exit
      expect do
        dry_run_cli_command(args, out: console_output)
      end.to raise_error(CommandHelpers::SystemExitWrapper)
    elsif expect_error
      expect do
        dry_run_cli_command(args, out: console_output)
      end.to raise_error(expect_error) do |error|
        expect(error.message).to include(with_message) if with_message
      end
    else
      result = dry_run_cli_command(args, out: console_output)
    end

    expect(console_output.string).to include(
      *messages.map do |msg|
        dry_run_of(msg)
      end
    )

    expect(console_output.string).not_to include(*exclude) unless exclude.empty?
    expect(console_output.string).to include(*logs) unless logs.empty?
    result
  end

  # Argument parsing helpers
  def parse_command_args(command_class, args)
    # This would need to be implemented based on Dry::CLI's argument parsing
    # For now, return a basic hash
    parsed = { options: {} }

    i = 0
    while i < args.length
      arg = args[i]

      case arg
      when "--dry-run"
        parsed[:options][:dry_run] = true
      when "--language", "-l"
        parsed[:options][:language] = args[i + 1]
        i += 1
      when "--config", "-c"
        parsed[:options][:config] = args[i + 1]
        i += 1
      else
        # Handle positional arguments based on command type
        if command_class == Parabot::Commands::Message
          parsed[:message] = arg
        elsif command_class == Parabot::Commands::Test
          parsed[:files] = (parsed[:files] || []) << arg
        end
      end

      i += 1
    end

    parsed
  end

  # Mock setup helpers
  def setup_command_environment(_command, options = {})
    # Mock configuration if requested
    mock_successful_config_load(options[:config]) if options[:config]

    # Mock tmux if requested
    if options[:tmux_behavior]
      tmux_manager = instance_double(Parabot::TmuxManager)
      allow(Parabot::TmuxManager).to receive(:new).and_return(tmux_manager)

      case options[:tmux_behavior]
      when :success
        mock_successful_tmux(tmux_manager)
      when :no_session
        mock_no_claude_session(tmux_manager)
      when :not_available
        mock_tmux_not_available(tmux_manager)
      end
    end

    # Mock test runner if requested
    if options[:test_runner_behavior]
      test_runner = instance_double(Parabot::TestRunner)
      allow(Parabot::TestRunner).to receive(:new).and_return(test_runner)

      case options[:test_runner_behavior]
      when :success
        test_result = double("TestResult", exit_status: 0, output: "test output", success?: true)
        allow(test_runner).to receive(:run_tests).and_return(test_result)
      when :failure
        test_result = double("TestResult", exit_status: 1, output: "test failed", success?: false)
        allow(test_runner).to receive(:run_tests).and_return(test_result)
      end
    end

    # Mock language detector if requested
    return unless options[:detected_language]

    language_detector = instance_double(Parabot::LanguageDetector)
    allow(Parabot::LanguageDetector).to receive(:new).and_return(language_detector)
    allow(language_detector).to receive(:detect_all_languages).and_return([options[:detected_language]])
  end

  # Command result validation
  def expect_successful_execution(&block)
    expect(&block).not_to raise_error
  end

  def expect_failed_execution(error_class = StandardError, message = nil, &block)
    if message
      expect(&block).to raise_error(error_class, /#{Regexp.escape(message)}/)
    else
      expect(&block).to raise_error(error_class)
    end
  end

  def expect_system_exit(exit_code = 1, &block)
    expect(&block).to raise_error(SystemExit) do |error|
      expect(error.status).to eq(exit_code)
    end
  end

  # Configuration helpers
  def ruby_config
    <<~YAML
      languages:
        ruby:
          file_extensions:
            - .rb
            - .rake
          test_command: "bundle exec rspec --format documentation"
    YAML
  end

  def elixir_config
    <<~YAML
      languages:
        elixir:
          file_extensions:
            - .ex
            - .exs
          test_command: "mix test"
    YAML
  end

  def javascript_config
    <<~YAML
      languages:
        javascript:
          file_extensions:
            - .js
            - .jsx
            - .mjs
          test_command: "npm test"
    YAML
  end

  def mixed_config
    <<~YAML
      languages:
        elixir:
          file_extensions:
            - .ex
            - .exs
          test_command: "mix test"
        javascript:
          file_extensions:
            - .js
            - .jsx
            - .mjs
          test_command: "npm test"
        ruby:
          file_extensions:
            - .rb
            - .rake
          test_command: "bundle exec rspec --format documentation"
    YAML
  end

  # Custom command testing
  def expect_dry_run_command(_command_name, expected_prompt, additional_args = "")
    full_expected_message = [expected_prompt, additional_args].reject(&:empty?).join(" ")

    # Use dry-run mode to avoid real tmux operations
    result = dry_run_cli_command([_command_name])

    combined_output = result.stdout + result.stderr
    expect(combined_output).to include("DRY RUN:")
    expect(combined_output).to include(full_expected_message)

    yield if block_given?
  end
end

# Result class for command execution
class CommandResult
  attr_accessor :success, :exit_code, :error, :stdout, :stderr

  def initialize(success:, exit_code:, error:)
    @success = success
    @exit_code = exit_code
    @error = error
    @stdout = ""
    @stderr = ""
  end

  def success?
    @success
  end

  def failure?
    !@success
  end
end
