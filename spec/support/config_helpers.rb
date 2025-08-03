# frozen_string_literal: true

module ConfigHelpers
  private

  def cleanup_config_file(path)
    return unless File.exist?(path)

    File.chmod(0o644, path) if File.stat(path).mode.to_s(8)[-3..] == "000"
    File.delete(path)
  end
end
