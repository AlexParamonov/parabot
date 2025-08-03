# frozen_string_literal: true

module PerformanceHelpers
  # Enable performance profiling in development
  def enable_test_profiling
    RSpec.configure do |config|
      if ENV["PROFILE"] || ENV["RSPEC_PROFILE"]
        config.profile_examples = ENV.fetch("PROFILE_COUNT", 10).to_i
        puts "🔍 Performance profiling enabled (showing top #{config.profile_examples} slowest examples)"
      end
    end
  end

  # Selective test running helpers
  def run_changed_tests_only
    changed_files = `git diff --name-only HEAD~1 spec/`.split("\n").select { |f| f.end_with?("_spec.rb") }

    if changed_files.any?
      puts "🎯 Running only changed test files: #{changed_files.join(', ')}"
      system("bundle exec rspec #{changed_files.join(' ')}")
    else
      puts "📂 No test files changed, running full suite"
      system("bundle exec rspec")
    end
  end

  # Fast test categories
  def run_unit_tests_only
    puts "⚡ Running unit tests only (excluding integration)"
    system("bundle exec rspec spec/lib/")
  end

  def run_integration_tests_only
    puts "🔗 Running integration tests only"
    system("bundle exec rspec spec/integration/")
  end

  def run_git_tests_only
    puts "🔧 Running git-related tests only"
    system("bundle exec rspec spec/lib/parabot/git_* spec/lib/parabot/thread_safe_*")
  end

  # Performance monitoring
  def benchmark_test_suite
    require "benchmark"

    puts "📊 Benchmarking test suite performance..."

    # Measure different test categories
    results = {}

    results[:unit] = Benchmark.realtime do
      system("bundle exec rspec spec/lib/ --format progress > /dev/null")
    end

    results[:integration] = Benchmark.realtime do
      system("bundle exec rspec spec/integration/ --format progress > /dev/null")
    end

    results[:total] = Benchmark.realtime do
      system("bundle exec rspec --format progress > /dev/null")
    end

    puts "\n📈 Performance Results:"
    puts "Unit tests:        #{(results[:unit] * 1000).round(2)}ms"
    puts "Integration tests: #{(results[:integration] * 1000).round(2)}ms"
    puts "Total suite:       #{(results[:total] * 1000).round(2)}ms"
    puts "Setup overhead:    #{((results[:total] - results[:unit] - results[:integration]) * 1000).round(2)}ms"

    # Recommendations
    if results[:total] > 5.0
      puts "\n⚠️  Suite is getting slow (>5s). Consider:"
      puts "   - Review slowest examples with PROFILE=1"
      puts "   - Split large integration tests"
      puts "   - Use focused test running (@focus tags)"
    elsif results[:total] > 2.0
      puts "\n🎯 Suite performance is good but monitor growth"
    else
      puts "\n✅ Excellent performance! Suite is fast and efficient"
    end

    results
  end

  # Memory usage monitoring
  def monitor_memory_usage
    require "objspace"

    puts "🧠 Memory usage analysis:"

    GC.start # Clean slate
    before_objects = ObjectSpace.count_objects
    before_memory = `ps -o rss= -p #{Process.pid}`.to_i

    yield if block_given?

    GC.start
    after_objects = ObjectSpace.count_objects
    after_memory = `ps -o rss= -p #{Process.pid}`.to_i

    object_growth = after_objects[:TOTAL] - before_objects[:TOTAL]
    memory_growth = after_memory - before_memory

    puts "Objects created: #{object_growth}"
    puts "Memory growth:   #{memory_growth}KB"

    puts "⚠️  High memory usage detected - check for leaks" if memory_growth > 50_000 # 50MB

    { objects: object_growth, memory_kb: memory_growth }
  end

  # CI optimization helpers
  def ci_optimized_test_run
    if ENV["CI"]
      puts "🚀 Running CI-optimized test suite"

      # Disable coverage in PR builds (faster)
      ENV["SKIP_COVERAGE"] = "1" if ENV["GITHUB_EVENT_NAME"] == "pull_request"

      # Use faster formatter
      system("bundle exec rspec --format progress --no-profile")
    else
      # Full local run with profiling
      system("bundle exec rspec --format documentation --profile 5")
    end
  end
end

# Usage examples (can be run from command line):
if __FILE__ == $0
  include PerformanceHelpers

  case ARGV[0]
  when "benchmark"
    benchmark_test_suite
  when "changed"
    run_changed_tests_only
  when "unit"
    run_unit_tests_only
  when "integration"
    run_integration_tests_only
  when "git"
    run_git_tests_only
  when "memory"
    monitor_memory_usage { system("bundle exec rspec") }
  else
    puts "Usage: ruby spec/support/performance_helpers.rb [benchmark|changed|unit|integration|git|memory]"
  end
end
