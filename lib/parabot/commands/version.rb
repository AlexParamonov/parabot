# frozen_string_literal: true

module Parabot
  module Commands
    class Version < Base
      desc "Show version information"

      def call(**)
        puts "Parabot Ruby CLI v#{Parabot::VERSION}"
        puts "A modern Ruby implementation of the Parabot TDD assistant"
        puts
        puts "Ruby version: #{RUBY_VERSION}"
        puts "Platform: #{RUBY_PLATFORM}"
      end
    end
  end
end
