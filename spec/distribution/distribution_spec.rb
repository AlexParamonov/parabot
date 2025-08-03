# frozen_string_literal: true

require "spec_helper"
require "fileutils"
require "tmpdir"

RSpec.describe "Distribution" do
  let(:project_root) { File.expand_path("../..", __dir__) }
  let(:build_script) { File.join(project_root, "scripts", "build-distribution") }
  let(:standalone_executable) { File.join(project_root, "exe", "parabot") }

  describe "standalone executable" do
    it "exists and is executable" do
      expect(File.exist?(standalone_executable)).to be true
      expect(File.executable?(standalone_executable)).to be true
    end

    it "works without bundler dependencies" do
      # Test in clean environment without bundler
      output = nil
      Dir.mktmpdir do |temp_dir|
        env = { "BUNDLE_GEMFILE" => nil, "RUBYLIB" => nil }
        output = `cd #{temp_dir} && env -i PATH=$PATH RUBY_VERSION=#{RUBY_VERSION} #{standalone_executable} --version 2>&1`
      end

      expect($?.success?).to be true
      expect(output).to include(Parabot::VERSION)
    end

    it "displays help without errors" do
      output = `#{standalone_executable} --help 2>&1`
      # Help commands may exit with non-zero status, focus on output content
      expect(output).to include("parabot")
      expect(output).to include("commands")
      expect(output).not_to include("ERROR")
      expect(output).not_to include("Exception")
    end
  end

  describe "build script" do
    let(:temp_build_dir) { Dir.mktmpdir }

    after { FileUtils.rm_rf(temp_build_dir) }

    it "exists and is executable" do
      expect(File.exist?(build_script)).to be true
      expect(File.executable?(build_script)).to be true
    end

    it "creates distributable artifacts" do
      output = `BUILD_DIR=#{temp_build_dir} #{build_script} 2>&1`
      expect($?.success?).to be true

      expected_executable = File.join(temp_build_dir, "parabot")
      expect(File.exist?(expected_executable)).to be true
      expect(File.executable?(expected_executable)).to be true
    end

    it "produces working executable" do
      # Build the distribution
      output = `BUILD_DIR=#{temp_build_dir} #{build_script} 2>&1`
      expect($?.success?).to be true

      built_executable = File.join(temp_build_dir, "parabot")

      # Test the built executable
      version_output = `#{built_executable} --version 2>&1`
      expect($?.success?).to be true
      expect(version_output).to include(Parabot::VERSION)
    end
  end

  describe "installation script" do
    let(:install_script_path) { File.join(project_root, "scripts", "install") }

    it "exists and is executable" do
      expect(File.exist?(install_script_path)).to be true
      expect(File.executable?(install_script_path)).to be true
    end

    it "contains platform detection logic" do
      script_content = File.read(install_script_path)
      expect(script_content).to include("detect_platform")
      expect(script_content).to include("Linux")
      expect(script_content).to include("Darwin")
    end

    it "contains installation directory logic" do
      script_content = File.read(install_script_path)
      expect(script_content).to include("determine_install_dir")
      expect(script_content).to include("/usr/local/bin")
      expect(script_content).to include("$HOME/bin")
    end
  end

  describe "gem distribution" do
    it "has proper gemspec configuration" do
      gemspec_path = File.join(project_root, "parabot.gemspec")
      expect(File.exist?(gemspec_path)).to be true

      # Load gemspec and verify key fields
      spec = Gem::Specification.load(gemspec_path)
      expect(spec.name).to eq("parabot")
      expect(spec.version.to_s).to eq(Parabot::VERSION)
      expect(spec.executables).to include("parabot")
      expect(spec.license).to eq("MIT")
    end

    it "can be built as a gem" do
      output = `cd #{project_root} && gem build parabot.gemspec 2>&1`
      expect($?.success?).to be true
      expect(output).to include("Successfully built RubyGem")

      # Clean up the built gem
      gem_file = Dir.glob(File.join(project_root, "parabot-*.gem")).first
      File.delete(gem_file) if gem_file && File.exist?(gem_file)
    end
  end
end
