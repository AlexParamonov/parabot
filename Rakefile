# frozen_string_literal: true

require "bundler/gem_tasks"
require "rspec/core/rake_task"
require "rubocop/rake_task"

RSpec::Core::RakeTask.new(:spec)
RuboCop::RakeTask.new

desc "Run tests"
task test: :spec

desc "Run tests and linting"
task default: %i[test rubocop]

desc "Console with parabot loaded"
task :console do
  require "bundler/setup"
  require_relative "lib/parabot"
  require "pry"
  Pry.start
end

desc "Install the gem locally"
task :install_local do
  sh "gem build parabot.gemspec"
  sh "gem install parabot-*.gem"
  sh "rm parabot-*.gem"
end

desc "Fast test runner with intelligent selection"
task :fast, [:options] do |t, args|
  require_relative 'spec/support/performance_helpers'

  options = (args[:options] || "").split

  if options.include?("--benchmark")
    include PerformanceHelpers
    benchmark_test_suite
  elsif options.include?("--unit")
    sh "bundle exec rspec --format documentation --pattern 'spec/lib/**/*_spec.rb'"
  elsif options.include?("--integration")
    sh "bundle exec rspec --format documentation --pattern 'spec/integration/**/*_spec.rb'"
  elsif options.include?("--changed")
    # Run tests for changed files (simplified version)
    sh "bundle exec rspec --format documentation"
  else
    sh "bundle exec rspec --format documentation"
  end
end
