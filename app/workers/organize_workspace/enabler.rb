# frozen_string_literal: true
# rubocop:disable all
module OrganizeWorkspace
  class Enabler < BaseWorker

    sidekiq_options queue: :im_configuration_population, retry: 3

    COMPLETED = 'completed'
    IN_PROGRESS = 'in_progress'
    STEPS = [
      MigrationService::Steps::OrganizeWs::ApiNamePopulator,
      MigrationService::Steps::OrganizeWs::ClearCache,
      MigrationService::Steps::OrganizeWs::PopulateImConfiguration,
      MigrationService::Steps::OrganizeWs::EnableFeature
    ]

    def perform(args)
      MigrationService::AccountService.log('OrganizeWorkspace Enabler Started', Itil::RedisKeys::ORGANIZE_WORKSPACE_MIGRATION % { account_id: Account.current.id })
      if Account.current.ws_configs_migration?
        set_tracker_status(COMPLETED)
        return
      end
      steps = STEPS

      if Account.current.instance_management_feature_enabled? && (Account.current.current_instance&.cloned? || Account.current.cloned_instances.other_active_instances.present?)
        MigrationService::AccountService.log('Skipping Steps since Instance Management (instance_management) is Enabled', Itil::RedisKeys::ORGANIZE_WORKSPACE_MIGRATION % { account_id: Account.current.id })
        steps = [MigrationService::Steps::OrganizeWs::EnableFeature]
      end

      set_tracker_status(IN_PROGRESS)
      MigrationService::AccountService.new(Account.current, Itil::RedisKeys::ORGANIZE_WORKSPACE_MIGRATION).perform(steps)
      set_tracker_status(COMPLETED)
      MigrationService::AccountService.log('OrganizeWorkspace Enabler Completed', Itil::RedisKeys::ORGANIZE_WORKSPACE_MIGRATION % { account_id: Account.current.id })
    end

    def set_tracker_status(status)
      BaseRedis.set_key(Itil::RedisKeys::ORGANIZE_WORKSPACE_ENABLE_TRACKER % { account_id: Account.current.id }, status)
    end
  end
end
# rubocop:enable all
