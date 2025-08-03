# frozen_string_literal: true

require_relative "lib/parabot/version"

Gem::Specification.new do |spec|
  spec.name = "parabot"
  spec.version = Parabot::VERSION
  spec.authors = ["Alexander Paramonov"]
  spec.email = ["alexander.n.paramonov@gmail.com"]

  spec.summary = "AI-powered Test-Driven Development parallel assistant with tmux integration"
  spec.description = "Parabot is a multi-language TDD assistant that provides intelligent test-driven development support across various programming languages and testing frameworks. Features tmux integration, YAML configuration, and automatic project type detection."
  spec.homepage = "https://github.com/AlexParamonov/parabot"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.0.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"

  # Specify which files should be added to the gem when it is released.
  spec.files = Dir.chdir(__dir__) do
    `git ls-files -z`.split("\x0").reject do |f|
      (File.expand_path(f) == __FILE__) ||
        f.start_with?(*%w[bin/ test/ spec/ features/ .git .circleci appveyor Gemfile])
    end
  end
  spec.bindir = "exe"
  spec.executables << "parabot"
  spec.require_paths = ["lib"]

  # Runtime dependencies
  spec.add_dependency "dry-cli", "~> 1.1"
  spec.add_dependency "config", "~> 5.0"
  spec.add_dependency "semantic_logger", "~> 4.15"

  # Development dependencies
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "rspec", "~> 3.12"
  spec.add_development_dependency "rubocop", "~> 1.21"
  spec.add_development_dependency "rubocop-rspec", "~> 2.0"
  spec.add_development_dependency "pry", "~> 0.14"
  spec.add_development_dependency "simplecov", "~> 0.22"
end
