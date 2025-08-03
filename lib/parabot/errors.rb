# frozen_string_literal: true

module Parabot
  class Error < StandardError; end

  class ConfigurationError < Error; end
  class TmuxError < Error; end
  class TestExecutionError < Error; end
  class LanguageDetectionError < Error; end
  class CommandError < Error; end
  class ValidationError < Error; end
end
