# frozen_string_literal: true

module InstanceManagement
  class TargetAccountValidator
    attr_accessor :export_creation, :config_set, :target_account, :target_account_id, :source_account_id, :source_user_api_name, :target_user, :source_workspace_mode, :export_workspace_api_name, :source_msp_mode

    def initialize(config_set, args)
      @config_set = config_set
      @export_workspace_api_name = config_set.workspace&.api_name
      @source_account_id = config_set.source_account_id
      @target_account_id = config_set.target_account_id
      @source_msp_mode = Account.current.msp_enabled?
      @source_user_api_name = args[:source_user_email_api_name]
      @source_workspace_mode = args[:source_workspace_mode]
      @export_creation = args[:validation_context].present? && args[:validation_context].eql?(:export)
    end

    # during export creation current account is source account hence shard switch is needed
    def validate_target_account
      return false unless validate_target_cloned_instance
      InstanceManagement::Helper::SwitchAccount.switch_account_and_run(target_account_id) do |_original_account, switched_account|
        @target_account = switched_account
        validate_account
      end
    end

    # during selective sync current account is target account hence shard switch not needed
    def validate_account
      @target_account = Account.current
      return false unless validate_user_present
      validate_target_account_permission
    end

    private

    def validate_target_cloned_instance
      return true if config_set.target_account_id.present? && config_set.target_cloned_instance.present?
      update_sync_status(:failed, :validation_failed, :target_account_not_present)
      false
    end

    def validate_user_present
      @target_user = target_account.users.find_by(api_name: source_user_api_name)
      Rails.logger.info "selective_sync_validate_user_present ::  #{target_user.inspect}"

      return true if target_user.present?
      update_sync_status(:permission_failed, :validation_failed, :user_not_present)
      return false
    end

    def validate_target_account_permission
      return false unless validate_account_mode
      return false unless validate_esm_mode
      allowed = workspace_api_names.all? do |workspace_api_name|
        target_workspace = Account.current.workspaces_from_cache.detect { |ws| ws.api_name.eql?(workspace_api_name) }&.make_current
        if target_workspace.blank?
          Rails.logger.error "Selective Sync terminated as target workspace #{workspace_api_name} not present in target account."
          update_sync_status(:failed, :validation_failed, :target_workspace_not_present)
          false
        elsif !selective_sync_privilege?
          Rails.logger.error "Selective Sync terminated due to lack of valid permissions for workspace #{workspace_api_name}."
          update_sync_status(:permission_failed, :permission_failed, :privilege_error, target_workspace.api_name)
          false
        else
          true
        end
      end

      Workspace.reset_current
      allowed
    end

    def workspace_api_names
      if export_creation
        [export_workspace_api_name]
      else
        config_set.config_set_items.map(&:workspace_api_name).compact.uniq
      end
    end

    def validate_esm_mode
      return true if source_workspace_mode == target_account.multi_workspace_mode?
      Rails.logger.error 'different_workspace_mode: Account is in different esm mode'
      update_sync_status(:failed, :validation_failed, :different_workspace_mode)
      false
    end

    def validate_account_mode
      return true if source_msp_mode == target_account.msp_enabled?
      Rails.logger.error 'different_account_mode: Source and target are in different msp mode'
      update_sync_status(:failed, :validation_failed, :different_account_mode)
      false
    end

    def update_sync_status(status, item_status, error_code, target_workspace_api_name = nil)
      update_export_error_code(error_code) and return if export_creation
      InstanceManagement::Helper::SwitchAccount.switch_account_and_run(source_account_id) do |_original_account, _switched_account|
        Account.fetch_by_id(source_account_id).make_current
        ActsAsTenant.current_tenant = Account.current
        config_set.update(status: InstanceManagement::ConfigSet.statuses[status])
        config_set_items = target_workspace_api_name.present? ? config_set.config_set_items.where(workspace_api_name: target_workspace_api_name) : config_set.config_set_items
        config_set_items.update_all(validation_message: error_code, status: InstanceManagement::ConfigSetItem.statuses[item_status])
      end
    end

    def update_export_error_code(error_code)
      config_set.errors.add(:base, I18n.t("activerecord.errors.models.instance_management/config_set.#{error_code}"))
    end

    def selective_sync_privilege?
      target_user.privilege?(:admin_tasks) || target_user.privilege?(:manage_account) ||
        target_user.privilege?(:manage_agents) || target_user.privilege?(:manage_workspace)
    end
  end
end
