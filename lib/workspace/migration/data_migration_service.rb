# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
module Workspace::Migration
  module DataMigrationService

    def self.set_ws_migration_thread
      RequestStore.store[:workspace_data_migration] = true
    end

    def self.clear_ws_migration_thread
      return unless RequestStore.exist?(:workspace_data_migration)
      RequestStore.store[:workspace_data_migration] = nil
    end

    def via_ws_migration_tool?
      RequestStore.store[:workspace_data_migration].present?
    end
  end
end
