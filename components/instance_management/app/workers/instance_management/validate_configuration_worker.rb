# frozen_string_literal: true

# Self clone verification
#
# SidekiqWorker.enqueue(InstanceManagement::ValidateConfigurationWorker, {
#   account_id: Account.current.id,
#     target_account_id: target_account_id,
#     user_email: 'anupama.kumari@freshworks.com',
#     action_on: 'self'
#     acts_as_tenant: true
# })
#
# Cross clone verification
#
# SidekiqWorker.enqueue(InstanceManagement::ValidateConfigurationWorker, {
#   account_id: 1160002260,
#     target_account_id: 1160002365,
#     user_email: 'anupama.kumari@freshworks.com',
#     action_on: 'cross',
#     acts_as_tenant: true
# })

module InstanceManagement
  class ValidateConfigurationWorker < BaseWorker
    sidekiq_options queue: :im_read_config, retry: 3

    def perform(args)
      begin
        ActsAsTenant.current_tenant = Account.current
        safe_send("#{args[:action_on]}_account_verification", args)
        send_mail(args[:user_email])
      rescue => e
        Rails.logger.info "IM Instance Configuration failed with exception #{e.message} backtrace #{e.backtrace.join("\n")}"
      end
    end

    private

    def self_account_verification(args)
      @source_account_data = []
      # name target_account_id here given is to resue cross account clone verification
      @target_account_id = Account.current.id

      Account.current.workspaces_from_cache.each do |workspace|
        workspace.make_current
        InstanceManagement::InstanceModulesConfiguration.instance_configurations.select { |_module_name, options| options[:parent].blank? }.keys.each do |module_type|
          next if module_type == 'AccountAdditionalConfiguration'
          module_handler = InstanceManagement::Core::ModuleFactory.get_handler(module_type)
          module_handler_data = module_handler.safe_send(:scoper).map { |record| InstanceManagement::EntityDependencyBlueprint.render_as_hash(record) }
          @source_account_data.concat(module_handler_data)
        end
      end
    end

    def cross_account_verification(args)
      @source_account_data = Account.current.instance_configurations
      @target_account_id = args[:target_account_id]
    end

    def keys_to_compare
      %i(workspace_api_name entity_api_name entity_type module_type parent_entity_api_name parent_ws_api_name parent_module_type)
    end

    def keys_to_show_in_report
      %i(workspace_api_name entity_id entity_api_name entity_type module_type title parent_entity_api_name parent_ws_api_name parent_module_type)
    end

    def missing_configuration
      InstanceManagement::Helper::SwitchAccount.switch_account_and_run(@target_account_id) do |_original_account, switched_account|
        formatted_missing_in_target = []
        @source_account_data.each do |source_data|
          instance_config_query_params = source_data.slice(*keys_to_compare)
          target_config = switched_account.instance_configurations.find_by(instance_config_query_params)
          next if target_config.present?
          formatted_missing_in_target << source_data.slice(*keys_to_show_in_report).values
        end
        Rails.logger.info "IM_CLONE_VERIFICATION:: #{formatted_missing_in_target.inspect}"
        formatted_missing_in_target
      end
    end

    def generate_csv
      CSVBridge.generate do |csv|
        csv << keys_to_show_in_report
        missing_configuration.each do |missing_in_target|
          csv << missing_in_target
        end
      end
    end

    def send_mail(user_email)
      mail_args = {
        from: Freshservice::Support.email,
        content: '<p>Please find the details attached</p>',
        to: user_email,
        cc: '',
        subject: 'Clone verification',
        csvs: {'instance_configuration.csv' => generate_csv}
      }
      CustomMailer.post(mail_args).deliver_custom
    end
  end
end
