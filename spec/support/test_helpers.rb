# frozen_string_literal: true

require "fileutils"
require "tmpdir"
require "yaml"
require "securerandom"

module TestHelpers
  # Environment helpers
  def with_env(env_vars)
    old_env = ENV.to_h.dup
    env_vars.each { |k, v| ENV[k] = v }
    yield
  ensure
    ENV.replace(old_env)
  end

  def with_temporary_directory
    Dir.mktmpdir do |temp_dir|
      # Create git repository for tests with local config only using absolute paths
      system("git -C #{temp_dir.shellescape} init --quiet") or raise "Failed to initialize git repo"
      system("git -C #{temp_dir.shellescape} config --local user.email 'test@example.com'") or raise "Failed to set git email"
      system("git -C #{temp_dir.shellescape} config --local user.name 'Test User'") or raise "Failed to set git name"

      yield temp_dir
    end
  end

  def with_thread_safe_test_environment
    with_temporary_directory do |temp_dir|
      test_home = File.join(temp_dir, "home")
      test_config_dir = File.join(temp_dir, "config", "parabot")

      FileUtils.mkdir_p([test_home, test_config_dir])

      with_env("HOME" => test_home, "XDG_CONFIG_HOME" => File.dirname(test_config_dir)) do
        yield(temp_dir, test_home, test_config_dir)
      end
    end
  end

  # File creation helpers
  def create_file(path, name, content = "")
    create_git_file_at_path(path, name, content)
  end

  def create_config(path, content)
    create_git_file_at_path(path, ".parabot.yml", content)
  end

  def create_and_load_config(path, content)
    create_config(path, content)
    config_file = File.join(path, ".parabot.yml")
    Parabot::Configuration.load(config_file, path)
  end

  def create_directory(path)
    FileUtils.mkdir_p(path)
  end

  # Git-aware file creation helpers
  def create_git_file(path, content = "", add_to_git: true)
    create_file(path, content)
    return unless add_to_git

    result = system("git add #{path.shellescape}")
    raise "Failed to add #{path} to git" unless result
  end

  def create_git_directory(path)
    create_directory(path)
    # Create .gitkeep to make directory trackable
    gitkeep_path = File.join(path, ".gitkeep")
    create_git_file(gitkeep_path, "", add_to_git: true)
  end

  def create_gitignore(patterns)
    content = patterns.is_a?(Array) ? patterns.join("\n") : patterns.to_s
    create_git_file(".gitignore", content, add_to_git: true)
  end

  def create_untracked_file(path, content = "")
    create_file(path, content)
    # Explicitly don't add to git - file will be seen by --others
  end

  def git_commit(message = "Test commit")
    system("git commit -m #{message.shellescape}") or raise "Git commit failed"
  end

  def verify_git_sees_files(expected_files)
    actual_files = `git ls-files --cached --others --exclude-standard`.split("\n").map(&:strip).reject(&:empty?)
    puts "Expected files: #{expected_files.inspect}"
    puts "Git sees files: #{actual_files.inspect}"
    expect(actual_files).to match_array(expected_files)
  end

  # ===========================================
  # THREAD-SAFE TEST HELPERS (NEW ARCHITECTURE)
  # ===========================================

  def with_thread_safe_test_environment
    # Maximum uniqueness: thread + process + microsecond timestamp + random
    unique_suffix = "#{Thread.current.object_id}-#{Process.pid}-#{(Time.now.to_f * 1_000_000).to_i}-#{SecureRandom.hex(4)}"

    Dir.mktmpdir("parabot-test-#{unique_suffix}-") do |temp_dir|
      test_home = File.join(temp_dir, "home")
      test_config_dir = File.join(temp_dir, "config", "parabot")

      FileUtils.mkdir_p([test_home, test_config_dir])

      # Initialize git repo using absolute path - no chdir needed
      git_init_at(temp_dir)

      # Use thread-local environment isolation
      original_env = ENV.to_h
      begin
        ENV["HOME"] = test_home
        ENV["XDG_CONFIG_HOME"] = File.dirname(test_config_dir)

        # Reset configuration cache to ensure fresh config loading
        Parabot::Configuration.reset!

        yield(temp_dir)
      ensure
        ENV.replace(original_env) # Always restore environment
        Parabot::Configuration.reset! # Clean up after test
      end
    end
  end

  def git_init_at(base_path)
    system("git -C #{base_path.shellescape} init --quiet") or raise "Failed to init git at #{base_path}"
    system("git -C #{base_path.shellescape} config --local user.email 'test@example.com'") or raise "Failed to set git email"
    system("git -C #{base_path.shellescape} config --local user.name 'Test User'") or raise "Failed to set git name"
  end

  def create_file_at_path(base_path, relative_path, content = "")
    full_path = File.join(base_path, relative_path)
    FileUtils.mkdir_p(File.dirname(full_path))
    File.write(full_path, content)
    full_path
  end

  def create_directory_at_path(base_path, relative_path)
    full_path = File.join(base_path, relative_path)
    FileUtils.mkdir_p(full_path)
    full_path
  end

  def create_git_file_at_path(base_path, relative_path, content = "", add_to_git: true)
    full_path = create_file_at_path(base_path, relative_path, content)
    if add_to_git
      result = system("git -C #{base_path.shellescape} add #{relative_path.shellescape}")
      raise "Failed to add #{relative_path} to git" unless result
    end
    full_path
  end

  def create_untracked_file_at_path(base_path, relative_path, content = "")
    create_file_at_path(base_path, relative_path, content)
  end

  def create_gitignore_at_path(base_path, patterns)
    content = patterns.is_a?(Array) ? patterns.join("\n") : patterns.to_s
    create_git_file_at_path(base_path, ".gitignore", content, add_to_git: true)
  end

  def git_commit_at_path(base_path, message = "Test commit")
    system("git -C #{base_path.shellescape} commit -m #{message.shellescape}") or raise "Git commit failed at #{base_path}"
  end

  def verify_git_sees_files_at_path(base_path, expected_files)
    actual_files = `git -C #{base_path.shellescape} ls-files --cached --others --exclude-standard`.split("\n").map(&:strip).reject(&:empty?)
    puts "Expected files at #{base_path}: #{expected_files.inspect}"
    puts "Git sees files: #{actual_files.inspect}"
    expect(actual_files).to match_array(expected_files)
  end

  # Thread-safe project creation
  def create_ruby_project_at_path(base_path)
    create_git_file_at_path(base_path, "Gemfile")
    create_git_file_at_path(base_path, "lib/my_app.rb")
    create_git_file_at_path(base_path, "spec/my_app_spec.rb")
  end

  def create_elixir_project_at_path(base_path)
    create_git_file_at_path(base_path, "mix.exs")
    create_git_file_at_path(base_path, "lib/my_app.ex")
    create_git_file_at_path(base_path, "test/my_app_test.exs")
  end

  def create_javascript_project_at_path(base_path)
    create_git_file_at_path(base_path, "package.json")
    create_git_file_at_path(base_path, "src/app.js")
    create_git_file_at_path(base_path, "test/app.test.js")
  end

  def create_typescript_project_at_path(base_path)
    create_git_file_at_path(base_path, "tsconfig.json")
    create_git_file_at_path(base_path, "package.json")
    create_git_file_at_path(base_path, "src/app.ts")
    create_git_file_at_path(base_path, "test/app.test.ts")
  end

  def create_kotlin_project_at_path(base_path)
    create_git_file_at_path(base_path, "build.gradle.kts")
    create_git_file_at_path(base_path, "src/main/kotlin/App.kt")
    create_git_file_at_path(base_path, "src/test/kotlin/AppTest.kt")
  end
end
