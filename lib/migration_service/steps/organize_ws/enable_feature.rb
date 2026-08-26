# frozen_string_literal: true
# rubocop:disable all
class MigrationService::Steps::OrganizeWs::EnableFeature < MigrationService::Steps::Base
  def perform
    if BaseRedis.get_key(self.class.name).eql?('true')
      MigrationService::AccountService.log(self.class.name, 'SKIPPED_DUE_TO_REDIS')
      return
    end
    begin
      MigrationService::AccountService.log("ws_data_migration: #{@account.ws_data_migration?}", self.class.name)
      @account.enable_ws_data_migration! unless @account.ws_data_migration?
      MigrationService::AccountService.log("ws_data_migration: #{@account.ws_data_migration?}", self.class.name)

      MigrationService::AccountService.log("ws_configs_migration: #{@account.ws_configs_migration?}", self.class.name)
      @account.enable_ws_configs_migration! unless @account.ws_configs_migration?
      MigrationService::AccountService.log("ws_configs_migration: #{@account.ws_configs_migration?}", self.class.name)

      MigrationService::AccountService.log('create_default_instance', self.class.name)
      result = InstanceManagement::ClonedInstance.find_by(cloned_account_id: @account.id)
      if result.blank?
        result = InstanceManagement::ClonedInstance.new(
            name: "#{Account.current.name} (#{I18n.t('instance_management.cloned_instance.production')})",
            description: I18n.t('instance_management.cloned_instance.production_description'),
            clone_type: InstanceManagement::ClonedInstance.clone_types[:test_instance],
            status: InstanceManagement::ClonedInstance.statuses[:completed],
            created_by: @account.system_user_from_cache&.api_name,
            updated_by: @account.system_user_from_cache&.api_name,
            source_account_id: @account.id,
            parent_account_id: @account.id,
            cloned_account_id: @account.id
        )
        def result.old_sandbox_status
        end
        result.save!
      end

      MigrationService::AccountService.log("result: #{result} cloned_instance: #{@account.cloned_instance.inspect}", self.class.name)
    rescue => e
      MigrationService::AccountService.log("e.message: #{e.message} backtrace #{e.backtrace.join("\n")}", 'EXCEPTION', self.class.name)
      @account.clear_ws_data_migration!
      @account.clear_ws_configs_migration!
      BaseRedis.set_key(Itil::RedisKeys::ORGANIZE_WORKSPACE_ENABLE_TRACKER % { account_id: Account.current.id }, 'error')
    end
  end
end
# rubocop:enable all
