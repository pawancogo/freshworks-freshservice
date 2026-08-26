# frozen_string_literal: true
# rubocop:disable all
class MigrationService::Steps::OrganizeWs::PopulateImConfiguration < MigrationService::Steps::Base

  attr_accessor :instance_config_ids_tracker

  VERIFICATION_BLOCK_KEY = "IM_IC_VERIFICATION_BLOCK_KEY"
  VERIFICATION_ACCOUNT_BLOCK_KEY = "IM_IC_VERIFICATION_BLOCK_KEY:%{account_id}"

  def perform
    if BaseRedis.get_key(self.class.name).eql?('true')
      MigrationService::AccountService.log(self.class.name, 'SKIPPED_DUE_TO_REDIS')
      return
    end
    @account.instance_configurations.in_batches.delete_all
    @account.instance_configuration_dependencies.in_batches.delete_all

    Account.current.cloned_account = true # assigning it to make sure can_populate_configuration returns true

    @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
    MigrationService::AccountService.log(Workspace.current, 'START', self.class.name)
    handler_modules = InstanceManagement::InstanceModulesConfiguration.global_configurations.select { |_module_name, options| options[:parent].blank? }
    populate_configurations(handler_modules)
    MigrationService::AccountService.log(Workspace.current, 'END', self.class.name)
  
    @account.workspaces.each do |workspace|
      next if workspace.global_workspace?
      workspace.make_current
      MigrationService::AccountService.log(Workspace.current, 'START', self.class.name)
      handler_modules = InstanceManagement::InstanceModulesConfiguration.local_configurations.select { |_module_name, options| options[:parent].blank? }
      populate_configurations(handler_modules)
      MigrationService::AccountService.log(Workspace.current, 'END', self.class.name)
    end
  
    SidekiqWorker.enqueue(InstanceManagement::DependencyCalculatorWorker, {
      account_id: @account.id,
      acts_as_tenant: true,
      action: :populate
    })
    MigrationService::AccountService.log('IM_CLONE Instance Configuration completed', self.class.name)
  end

  def verify
    return if BaseRedis.get_key(VERIFICATION_ACCOUNT_BLOCK_KEY % {account_id: @account.id}) || BaseRedis.get_key(VERIFICATION_BLOCK_KEY)

    @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
    MigrationService::AccountService.log(Workspace.current.inspect, Workspace.current.display_id, 'START', self.class.name, 'Verification')
    handler_modules = InstanceManagement::InstanceModulesConfiguration.global_configurations.select { |_module_name, options| options[:parent].blank? }
    verify_configurations(handler_modules)
    MigrationService::AccountService.log(Workspace.current.inspect, Workspace.current.display_id, 'END', self.class.name, 'Verification')

    @account.workspaces.each do |workspace|
      next if workspace.global_workspace?
      workspace.make_current
      MigrationService::AccountService.log(Workspace.current.inspect, Workspace.current.display_id, 'START', self.class.name, 'Verification')
      handler_modules = InstanceManagement::InstanceModulesConfiguration.local_configurations.select { |_module_name, options| options[:parent].blank? }
      verify_configurations(handler_modules)
      MigrationService::AccountService.log(Workspace.current.inspect, Workspace.current.display_id, 'END', self.class.name, 'Verification')
    end
    MigrationService::AccountService.log('IM_CLONE Instance Configuration Verification completed', self.class.name, 'Verification')

    acc_ic_count = @account.instance_configurations.count
    self.instance_config_ids_tracker.uniq!
    if acc_ic_count != self.instance_config_ids_tracker.size
      MigrationService::AccountService.log("acc_ic_count: #{acc_ic_count} configuration_count: #{self.instance_config_ids_tracker.size} #{acc_ic_count > self.instance_config_ids_tracker.size ? 'UNEXPECTED_ENTRIES' : 'MISSING_ENTRIES'}", 'IC_COUNT_MISMATCH', self.class.name, 'Verification')
      untracked_ids = @account.instance_configurations.where.not(id: self.instance_config_ids_tracker).where.not(module_type: 'UserConfiguration').collect(&:id)
      MigrationService::AccountService.log("untracked_ids: #{untracked_ids.to_json.inspect}", 'UNTRAKCED_ENTRIES', self.class.name, 'Verification')
    end
  end

  def populate_configurations(handler_modules)
    handler_modules.each do |module_type, module_config_data|
      next if module_type == 'AccountAdditionalConfiguration'
      MigrationService::AccountService.log(module_type, 'START', self.class.name)
      begin
        module_handler = InstanceManagement::Core::ModuleFactory.get_handler(module_type)
        # we can ignore configuration population in clone , because configuration for those models will be pushed via SDK
        remote_module = Account.current.er_sandbox_sdk? && !!module_config_data[:remote]
        if remote_module
          MigrationService::AccountService.log(module_type, 'SKIPPED REMOTE', self.class.name)
        else
          module_handler.safe_send(:populate_all_configuration)
        end
      rescue => e
        MigrationService::AccountService.log("IM_CLONE Instance Configuration failed for module_type:: #{module_type.inspect} with exception #{e.message} backtrace #{e.backtrace.join("\n")}", module_type, 'EXCEPTION', self.class.name)
      end
      MigrationService::AccountService.log(module_type, 'END', self.class.name)
    end
  end

  def verify_configurations(handler_modules)
    self.instance_config_ids_tracker ||= []

    handler_modules.each do |module_type, module_config_data|
      next if module_type == 'AccountAdditionalConfiguration' || module_type == 'UserConfiguration'

      MigrationService::AccountService.log(module_type, Workspace.current.display_id, 'START', self.class.name, 'Verification')

      begin
        module_handler = InstanceManagement::Core::ModuleFactory.get_handler(module_type)
        # we can ignore configuration population in clone , because configuration for those models will be pushed via SDK
        remote_module = Account.current.er_sandbox_sdk? && !!module_config_data[:remote]
        if remote_module
          MigrationService::AccountService.log(module_type, Workspace.current.display_id, 'SKIPPED', self.class.name, 'Verification')
        else
          instance_config_ids = module_handler.send(:verify_all_configurations)

          if instance_config_ids.present?
            self.instance_config_ids_tracker.concat(instance_config_ids)
          end
        end
      rescue => e
        MigrationService::AccountService.log("Instance Configuration failed for module_type:: #{module_type.inspect} with exception #{e.message} backtrace #{e.backtrace.join("\n")}", Workspace.current.display_id, module_type, 'EXCEPTION', self.class.name, 'Verification')
      end

      MigrationService::AccountService.log(module_type, Workspace.current.display_id, 'END', self.class.name, 'Verification')
    end 
  end
end
# rubocop:enable all
