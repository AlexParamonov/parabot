# frozen_string_literal: true

# require "simplecov"
# SimpleCov.start do
#   add_filter "/spec/"
#   add_filter "/vendor/"
# end

require "bundler/setup"
require "parabot"
require "pry"
require "stringio"
require "tempfile"

# Load all support files
Dir[File.join(__dir__, "support", "**", "*.rb")].sort.each { |f| require f }

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  # config.example_status_persistence_file_path = ".rspec_status"

  # Disable RSpec exposing methods globally on Module and main
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end

  # Include helper modules
  config.include TestHelpers
  config.include TmuxHelpers
  config.include ConfigHelpers
  config.include CommandHelpers

  # Reset configuration before each test
  config.before do
    Parabot::Configuration.reset!
  end
end
