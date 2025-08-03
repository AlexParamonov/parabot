# frozen_string_literal: true

require "spec_helper"
require "parabot/language_inference"

RSpec.describe Parabot::LanguageInference do
  describe ".infer_extensions" do
    it "returns known extensions for common languages" do
      expect(described_class.infer_extensions("python")).to include(".py", ".pyx", ".pyi")
      expect(described_class.infer_extensions("java")).to include(".java")
      expect(described_class.infer_extensions("go")).to include(".go")
    end

    it "returns generic extension for unknown languages" do
      expect(described_class.infer_extensions("unknownlang")).to eq([".unknownlang"])
    end

    it "handles case insensitive language names" do
      expect(described_class.infer_extensions("Python")).to include(".py")
      expect(described_class.infer_extensions("JAVA")).to include(".java")
    end
  end

  describe ".infer_test_dirs" do
    it "returns known test directories for common languages" do
      expect(described_class.infer_test_dirs("python")).to include("tests", "test")
      expect(described_class.infer_test_dirs("java")).to include("src/test/java", "test")
      expect(described_class.infer_test_dirs("go")).to include(".") # Go tests alongside source
    end

    it "returns generic test directories for unknown languages" do
      expect(described_class.infer_test_dirs("unknownlang")).to eq(%w[test tests])
    end
  end

  describe ".infer_project_files" do
    it "returns known project files for common languages" do
      expect(described_class.infer_project_files("python")).to include("requirements.txt", "setup.py")
      expect(described_class.infer_project_files("java")).to include("pom.xml", "build.gradle")
      expect(described_class.infer_project_files("rust")).to include("Cargo.toml", "Cargo.lock")
    end

    it "returns empty array for unknown languages" do
      expect(described_class.infer_project_files("unknownlang")).to eq([])
    end
  end
end
