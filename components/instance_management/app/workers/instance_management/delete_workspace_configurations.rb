# frozen_string_literal: true
module InstanceManagement
  class DeleteWorkspaceConfigurations < BaseWorker
    sidekiq_options queue: :im_configuration_population

    def perform(args)
      if args[:ws_api_name].blank? || args[:ws_display_id].blank?
        ::Utils::TaggedLogger.info("message = missing required args | args = #{args.inspect}", self.class.name.demodulize, 'RemoveConfig')
        return
      end
      workspace = fetch_workspace(args)
      delete_confs(workspace)
      update_api_name(workspace)
    rescue => e
      ::Utils::TaggedLogger.info(e.message, self.class.name.demodulize, 'RemoveConfig', 'Exception', nrel: 1)
      ::Utils::TaggedLogger.info(e.backtrace, self.class.name.demodulize, 'RemoveConfig', 'Exception')
    end

    def fetch_workspace(args)
      workspace = Account.current.workspaces.find_by(api_name: args[:ws_api_name])
      raise StandardError.new("message = Workspace not found | args = #{args.inspect}") if workspace.blank? || workspace.display_id != args[:ws_display_id]
      workspace
    end

    def delete_confs(workspace)
      bs = ::FreshdeskCore::WorkspaceDestroy::BATCH_SIZE
      workspace.configurations.select(:id).find_in_batches(batch_size: bs) do |batch|
        ics = batch.map(&:id)
        begin
          InstanceManagement::InstanceConfigurationDependency.where(configuration_id: ics).select(:id).find_in_batches(batch_size: bs) do |batch|
            icds = batch.map(&:id)
            InstanceManagement::Utils.retry_on_deadlock_timeout do
              InstanceManagement::InstanceConfigurationDependency.where(id: icds).delete_all
            end
          end

          InstanceManagement::InstanceConfigurationDependency.where(dependent_configuration_id: ics).select(:id).find_in_batches(batch_size: bs) do |batch|
            icds = batch.map(&:id)
            InstanceManagement::Utils.retry_on_deadlock_timeout do
              InstanceManagement::InstanceConfigurationDependency.where(id: icds).delete_all
            end
          end

          InstanceManagement::Utils.retry_on_deadlock_timeout do
            InstanceManagement::InstanceConfiguration.where(id: ics).delete_all
          end
        rescue => e
          message = "message = #{e.message} | ws_api_name = #{workspace.api_name} | config_ids = #{ics}"
          ::Utils::TaggedLogger.info(message, self.class.name.demodulize, 'RemoveConfig', 'Exception', 'ConfigDelete', nrel: 1)
          ::Utils::TaggedLogger.info(e.backtrace, self.class.name.demodulize, 'RemoveConfig', 'Exception', 'ConfigDelete')
        end
      end
    end

    def update_api_name(workspace)
      begin
        workspace.update_columns(api_name: nil)
      rescue => e
        message = "message = #{e.message} | account_id = #{Account.current.id} | ws_api_name = #{workspace.api_name}"
        ::Utils::TaggedLogger.info(message, self.class.name.demodulize, 'RemoveConfig', 'Exception', 'NullifyApiName', nrel: 1)
        ::Utils::TaggedLogger.info(e.backtrace, self.class.name.demodulize, 'RemoveConfig', 'Exception', 'NullifyApiName')
      end
    end
  end
end
