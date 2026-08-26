# frozen_string_literal: true
module RuboCop
  module Cop
    class SchemaCorrector < RuboCop::Cop::Base
      VERSION_NOT_UNIQ_MSG = 'Please ensure new migration version is always unique'.freeze
      SCHEMA_NOT_UPDATED_MSG = 'Please update version in schema.rb to %<latest>p. '.freeze

      def on_send(node)
        return unless in_migration?(node)
        
        file_path = processed_source.file_path
        file_version = current_file_version(file_path)
        
        add_offense(processed_source.ast.loc.expression, message: VERSION_NOT_UNIQ_MSG) unless unique_version?(file_version)
        add_offense(processed_source.ast.loc.expression, message: format(SCHEMA_NOT_UPDATED_MSG, latest: existing_versions.max)) unless schema_updated?(file_version)
      end

      private

      def in_migration?(node)
        return false unless node&.type == :send
        node.source.split('[').first == 'ActiveRecord::Migration'
      end

      def current_file_version(file_path)
        file_path.split('db/migrate/')[1].split('_')[0].to_i
      end

      def version_from_schema
        @schema_version ||= begin
          path = 'db/schema.rb'
          return 0 unless File.exist?(path)

          # Agnostic to format (e.g., [6.1], [7], [7.0.1]) and ignores comments
          version_line = File.foreach(path).find { |line| line.strip.start_with?('ActiveRecord::Schema') }
          
          # Safely handles missing lines and strips underscores/parentheses: 
          # "2026_02_18_235331)" -> 20260218235331
          version_line ? version_line.split('version:').last.scan(/\d/).join.to_i : 0
        end
      end

      def unique_version?(file_version)
        existing_versions.count(file_version) == 1
      end

      def schema_updated?(file_version)
        version_from_schema == existing_versions.max
      end

      def existing_versions
        @existing_versions ||= begin
          main_migrations = Dir.glob('db/migrate/*').map { |file| file.split('db/migrate/')[1].split('_')[0].to_i }
          component_migrations = Dir.glob('components/**/db/migrate/*').map { |file| file.split('db/migrate/')[1].split('_')[0].to_i }
          main_migrations + component_migrations
        end
      end
    end
  end
end
