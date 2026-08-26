# frozen_string_literal: true
module InstanceManagement
  class WorkspaceConfigMigrationWorker < BaseWorker
    sidekiq_options queue: :im_workspace_tools, retry: 3

    def perform(args)
      Rails.logger.tagged("IM_WORKSPACE_CONFIG_MIGRATION account_id:#{args[:account_id]}, config_set_id: #{args[:config_set_id]} ") do
        InstanceManagement::Core::WorkspaceConfigMigrator.new.migrate(args)
      end
    end
  end
end
