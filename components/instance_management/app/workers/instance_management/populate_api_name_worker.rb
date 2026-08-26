# frozen_string_literal: true
module InstanceManagement
  class PopulateApiNameWorker < BaseWorker
    sidekiq_options queue: :im_instance_creation

    def perform(args)
      account = Account.current
      ActsAsTenant.current_tenant = account
      update_config_set_items_entity_ids(account)  if args[:update_ic_and_csi]

      klass = MigrationService::Steps::OrganizeWs::ApiNamePopulator

      repop_service = klass.new(account)
      repop_service.perform

      ci = InstanceManagement::ClonedInstance.find_by(cloned_account_id: account.id, parent_account_id: account.id)
      ci && ci.update_columns(status: InstanceManagement::ClonedInstance.statuses[:created])

      config_set = create_configuration_config_set(account)
      MicroserviceFlowService.update_services_meta(config_set)
      InstanceManagement::ManageConfigurationWorker.new.perform({
        account_id: account.id,
        acts_as_tenant: true,
        action: :populate,
        config_set_id: config_set.id,
        status_update: false
      })

      update_config_set_items_api_names(account) if args[:update_ic_and_csi]

      klass.update_migration_status(account, 'completed')
      ::Utils::TaggedLogger.info('message = allow instance creation', 'PopulateApiName', 'Worker')
    rescue => e
      ::Utils::TaggedLogger.info("message = #{e.message}", 'Exception', 'PopulateApiName', 'Worker', nrel: 1)
      ::Utils::TaggedLogger.info("backtrace = #{e.backtrace}", 'Exception', 'PopulateApiName', 'Worker')
    end

    def update_config_set_items_api_names(account)
      config_set_items_by_type = Hash.new { |hash, key| hash[key] = [] }
      id_type_to_api_name = {}

      group_config_set_items_by_type(account, config_set_items_by_type)
      populate_api_names_lookup(account, config_set_items_by_type, id_type_to_api_name)
      update_items_with_api_names(account, id_type_to_api_name)
    end

    def update_config_set_items_entity_ids(account)
      @config_set_ids = fetch_config_set_ids(account)
      config_set_api_names = fetch_config_set_api_names(account)

      api_name_type_to_entity_id = build_entity_lookup(account, config_set_api_names)
      update_items_with_entity_ids(account, api_name_type_to_entity_id)
    end

    def create_configuration_config_set(account)
      InstanceManagement::ConfigSet.create!(
        name: "Account Configuration Sync Config Set - #{Time.now.to_i}",
        operation_type: :configuration_set,
        operation_context: :clone_account,
        source_account_id: account.id,
        target_account_id: account.id,
        source_instance_id: account.cloned_instance.id,
        target_instance_id: account.cloned_instance.id,
        workspace_id: account.workspaces.primary_workspace.display_id,
        created_by: account.roles.account_admin_role.users.where(active: true).first.id
      )
    end

    private

    def group_config_set_items_by_type(account, grouped_items)
      account.config_set_items
             .where(config_set_id: @config_set_ids)
             .select(:id, :entity_type, :entity_id)
             .find_in_batches do |batch|
        batch.each do |item|
          grouped_items[item.entity_type] << item.entity_id if item.entity_id
        end
      end
    end

    def populate_api_names_lookup(account, grouped_items, lookup)
      grouped_items.each do |entity_type, entity_ids|
        account.instance_configurations
               .where(entity_type: entity_type, entity_id: entity_ids.compact)
               .pluck(:entity_api_name, :entity_id, :entity_type, :workspace_api_name)
               .each do |api_name, entity_id, type, ws_api_name|
          lookup["#{entity_id}~#{type}~#{ws_api_name}"] = api_name
        end
      end
    end

    def update_items_with_api_names(account, lookup)
      account.config_set_items
             .where(config_set_id: @config_set_ids)
             .find_in_batches do |batch|
        batch.each do |item|
          key = "#{item.entity_id}~#{item.entity_type}~#{item.workspace_api_name}"
          next unless lookup.key?(key)
          item.update_columns(entity_api_name: lookup[key])
        end
      end
    end

    def fetch_config_set_ids(account)
      account.config_sets
             .where(
               operation_context: InstanceManagement::ConfigSet.operation_contexts[:workspace_migration],
               status: InstanceManagement::ConfigSet.statuses[:not_initiated]
             )
             .ids
    end

    def fetch_config_set_api_names(account)
      account.config_set_items
             .where(config_set_id: @config_set_ids, entity_id: nil)
             .distinct
             .pluck(:entity_api_name)
    end

    def build_entity_lookup(account, api_names)
      lookup = {}
      account.instance_configurations
             .where(entity_api_name: api_names)
             .find_in_batches do |batch|
        batch.each do |instance_config|
          key = "#{instance_config.entity_api_name}~#{instance_config.entity_type}~#{instance_config.workspace_api_name}"
          lookup[key] = instance_config.entity_id
        end
      end
      lookup
    end

    def update_items_with_entity_ids(account, lookup)
      account.config_set_items
             .where(config_set_id: @config_set_ids, entity_id: nil)
             .find_in_batches do |batch|
        batch.each do |item|
          key = "#{item.entity_api_name}~#{item.entity_type}~#{item.workspace_api_name}"
          next unless lookup.key?(key)
          item.update_columns(entity_id: lookup[key])
        end
      end
    end
  end
end
