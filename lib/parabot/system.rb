require "semantic_logger"

module Parabot
  class System
    PARABOT_DIR = ".parabot".freeze

    class << self
      def logger
        SemanticLogger["Parabot"]
      end

      def determine_path(filename, project_root)
        return filename if Pathname.new(filename).absolute?

        File.join(project_root, filename)
      end

      def determine_system_path(filename, project_root)
        ensure_parabot_directory_in(project_root)
        File.join(project_root, PARABOT_DIR, filename)
      end

      def determine_config_path(relative_path)
        File.join(__dir__, "../../config", relative_path)
      end

      private

      def ensure_parabot_directory_in(project_root)
        path = File.join(project_root, PARABOT_DIR)

        unless Dir.exist?(path)
          FileUtils.mkdir_p(path)
          logger.info("Created parabot directory: #{path}")
        end
      rescue SystemCallError => e
        logger.warn("Cannot create parabot directory #{path}: #{e.message}")
      end
    end
  end
end
