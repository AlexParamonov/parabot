# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "fileutils"

RSpec.describe "Bundler Isolation" do
  let(:project_root) { File.expand_path("../..", __dir__) }
  let(:parabot_exe) { File.join(project_root, "exe", "parabot") }

  describe "gem executable isolation from project Gemfiles" do
    it "should work in directories with conflicting Gemfiles" do
      Dir.mktmpdir do |temp_dir|
        # Create a project with conflicting gem versions
        gemfile_path = File.join(temp_dir, "Gemfile")
        File.write(gemfile_path, <<~GEMFILE)
          source "https://rubygems.org"
          gem "concurrent-ruby", "1.0.0"  # Intentionally old version
          gem "dry-cli", "0.5.0"          # Intentionally old version
        GEMFILE

        # Try to run parabot from this directory
        output = nil
        status = nil
        Dir.chdir(temp_dir) do
          output = `#{parabot_exe} --version 2>&1`
          status = $?.success?
        end

        # Should work despite conflicting Gemfile
        expect(status).to be(true), "Parabot should work despite conflicting Gemfile. Output: #{output}"
        expect(output).to include("Parabot Ruby CLI")
        expect(output).not_to include("Gem::LoadError")
        expect(output).not_to include("already activated")
      end
    end

    it "should work in directories with Bundler projects" do
      Dir.mktmpdir do |temp_dir|
        # Create a realistic Rails-like project structure
        gemfile_path = File.join(temp_dir, "Gemfile")
        gemfile_lock_path = File.join(temp_dir, "Gemfile.lock")

        File.write(gemfile_path, <<~GEMFILE)
          source "https://rubygems.org"
          ruby "3.2.2"

          gem "rails", "~> 7.0"
          gem "concurrent-ruby", "1.3.4"  # Specific version that might conflict
        GEMFILE

        # Create a minimal Gemfile.lock
        File.write(gemfile_lock_path, <<~GEMFILE_LOCK)
          GEM
            remote: https://rubygems.org/
            specs:
              concurrent-ruby (1.3.4)

          PLATFORMS
            ruby

          DEPENDENCIES
            concurrent-ruby (= 1.3.4)

          RUBY VERSION
            ruby 3.2.2
        GEMFILE_LOCK

        # Test parabot execution from project directory
        output = nil
        status = nil
        Dir.chdir(temp_dir) do
          output = `#{parabot_exe} --version 2>&1`
          status = $?.success?
        end

        expect(status).to be(true), "Parabot should work in Bundler projects. Output: #{output}"
        expect(output).to include("Parabot Ruby CLI")
        expect(output).not_to include("LoadError")
      end
    end

    it "should use its own dependencies regardless of project context" do
      Dir.mktmpdir do |temp_dir|
        # Create project with NO parabot dependencies
        gemfile_path = File.join(temp_dir, "Gemfile")
        File.write(gemfile_path, <<~GEMFILE)
          source "https://rubygems.org"
          gem "rake"  # Only rake, no parabot dependencies
        GEMFILE

        output = nil
        status = nil
        Dir.chdir(temp_dir) do
          output = `#{parabot_exe} --version 2>&1`
          status = $?.success?
        end

        # Should still work using its own gem dependencies - warnings are OK, errors are not
        expect(output).to include("Parabot Ruby CLI")
        expect(output).to include("v1.0.0")

        # Most importantly - should NOT have the fatal LoadError you reported
        expect(output).not_to include("Gem::LoadError")
        expect(output).not_to include("check_for_activated_spec!")
        expect(output).not_to include("You have already activated")

        # Should exit successfully despite any warnings
        expect(status).to be(true), "Parabot should work despite warnings. Output: #{output}"
      end
    end
  end
end
