# frozen_string_literal: true
module InstanceManagement
  module ConfigurationConcern
    extend ActiveSupport::Concern
    include InstanceManagement::InstanceConfigurationHelper

    included do
      after_commit :populate_configuration, on: :create if respond_to?(:after_commit)
      after_commit :handle_configuration_on_update, on: :update if respond_to?(:after_commit)
      after_commit :remove_configuration, on: :destroy if respond_to?(:after_commit)
      after_commit :update_dependency_im_configuration, on: %i(create update) if respond_to?(:after_commit)
    end

    def self.included(base)
      base.extend ClassMethods
    end

    module ClassMethods
      def bulk_handle_configuration(deleted_records, updated_records, config_name)
        return unless can_populate_configuration?
        bulk_remove_configuration(deleted_records, config_name)
        bulk_populate_configuration(updated_records, config_name)
      end

      private

      def bulk_config_values(updated_records, config_name = nil)
        ws_api_name = updated_records.collect { |rec| rec.safe_send(:ws_api_name) }.uniq
        config_name ||= updated_records.first&.safe_send(:configuration_name)
        entity_api_name = updated_records.collect(&:entity_api_name)
        instance_config_by_api_name = Account.current.instance_configurations.where(workspace_api_name: ws_api_name, module_type: config_name, entity_api_name: entity_api_name).index_by(&:entity_api_name)
        updated_records.each_with_object([]) do |record, data_models|
          data = instance_config_by_api_name[record.safe_send(:entity_api_name)]
          data = Account.current.instance_configurations.new(workspace_api_name: record.safe_send(:ws_api_name), module_type: config_name, entity_api_name: record.safe_send(:entity_api_name)) if data.nil?
          data.assign_attributes(record.safe_send(:configuration_params))
          if data.entity_api_name.blank?
            ::Utils::TaggedLogger.info("message = record: #{record.inspect} | data: #{data.inspect} | model = #{try(:class).inspect}", 'BULK_CONFIG_VALUES', 'API_NAME_BLANK')
            next
          end
          data_models << data
        end
      end

      def bulk_populate_configuration(updated_records, config_name = nil)
        data = bulk_config_values(updated_records, config_name)
        InstanceManagement::InstanceConfiguration.import! data, validate: true, on_duplicate_key_update: %i[entity_id entity_type title parent_entity_api_name created_by updated_by created_at updated_at required]
      end

      def bulk_populate_dependencies(updated_records)
        data = bulk_config_values(updated_records)
        bulk_compute_dependencies(data)
      end

      def bulk_compute_dependencies(data)
        InstanceManagement::Helper::BulkComputeDependencies.new.perform({ module_types: data.map(&:module_type).uniq, entity_api_names: data.map(&:entity_api_name), workspace_api_names: data.map(&:workspace_api_name).uniq})
      end

      def bulk_remove_configuration(deleted_records, config_name)
        api_names = deleted_records.map(&:entity_api_name)
        Workspace.current.configurations.where(entity_api_name: api_names, workspace_api_name: Workspace.current.entity_api_name, module_type: config_name).destroy_all
      end

      def can_populate_configuration?
        # parent account, child account, account with tools
        (Account.current.instance_management_enabled? && (Account.current.current_instance&.completed? || Account.current.cloned_instances.other_active_instances.present?)) || Account.current.cloned_account? || Account.current.ws_configs_migration?
      end
    end

    def update_dependency_im_configuration
      true
    end

    def populate_configuration(assoc_dep = false)
      if RequestStore.store[:skip_inst_config_action].present?
        ::Utils::TaggedLogger.info('message = skipping configuration action '\
          "| model = #{try(:class).inspect} | id = #{try(:id).inspect}", 'RemoveConfig')
        return
      end
      return unless configuration_allowed?
      begin
        skip_pop_conf = ::MigrationService::Utils::BackfillApiNamePopulator.insp_empty_api_name_on_pop_conf(find_params, self)
        return if skip_pop_conf

        instance_config = find_instance_configuration
        compute_dependencies(instance_config) if can_populate_dependency?(instance_config, assoc_dep)
      rescue => e
        Rails.logger.error("POPULATE_CONFIGURATION_FAILED:: model=#{self.class.name}, account_id: #{Account.current.id}, id=#{id}, message=#{e.message}, trace=#{e.backtrace}")
        NewRelic::Agent.notice_error(e, {description: "POPULATE_CONFIGURATION_FAILED:: model=#{self.class.name}, account_id: #{Account.current.id} \n id=#{id}, message=#{e.message}, trace=#{e.backtrace}"})
      end
    end

    def handle_configuration_on_update
      return unless can_populate_configuration?
      if remove_configuration?
        remove_configuration
      else
        populate_configuration
      end
    end

    def remove_configuration
      if RequestStore.store[:skip_inst_config_action].present?
        ::Utils::TaggedLogger.info('message = skipping configuration action '\
          "| model = #{try(:class).inspect} | id = #{try(:id).inspect}", 'RemoveConfig')
        return
      end
      return unless can_populate_configuration?
      begin
        return unless entity_api_name || previous_changes[:entity_api_name] || previous_changes[:api_name]
        entity = entity_configuration || entity_configuration_by_id
        entity&.destroy
      rescue => e
        Rails.logger.error("REMOVE_CONFIGURATION_FAILED:: model=#{self.class.name}, account_id: #{Account.current.id}, id=#{id}, message=#{e.message}, trace=#{e.backtrace}")
        NewRelic::Agent.notice_error(e, {description: "REMOVE_CONFIGURATION_FAILED:: model=#{self.class.name}, account_id: #{Account.current.id} \n id=#{id}, message=#{e.message}, trace=#{e.backtrace}"})
      end
    end

    def compute_dependencies(instance_config)
      return if compute_dependencies_already_enqueued?(instance_config.id)

      SidekiqWorker.enqueue(InstanceManagement::ComputeDependenciesWorker, { configuration_id: instance_config.id })
      set_compute_dependencies_enqueued_keys(instance_config.id)
    end

    def configuration_label
      title
    end

    def configuration
      Account.current.instance_configurations.find_by(find_params)
    end

    def entity_api_name
      respond_to?(:im_api_name, true) ? im_api_name : api_name
    end

    def get_configuration_entity_type
      self.class.name || ''
    end

    private

    def can_populate_configuration?
      # parent account, child account, account with tools
      (Account.current.instance_management_enabled? && (Account.current.current_instance&.completed? || Account.current.cloned_instances.other_active_instances.present?)) || Account.current.cloned_account? || Account.current.ws_configs_migration? || test_env?
    end

    def add_configuration?
      respond_to?(:populate_configuration?) ? populate_configuration? : true
    end

    def configuration_allowed?
      (can_populate_configuration? && add_configuration?) || test_env?
    end

    # The flag check was ensuring that the configuration is populated for instance_management test module.
    #   Post the flag cleanup the same thing is handled by Account level feature check
    def test_env?
      instance_management_included = Account.current.features_included?(:instance_management)
      instance_management_enabled_included = Account.current.features_included?(:instance_management_enabled)
      is_test_env = Rails.env.test?
      instance_management_included && instance_management_enabled_included && is_test_env
    end

    def find_instance_configuration
      instance_config = Account.current.instance_configurations.find_or_initialize_by(find_params)
      instance_config.assign_attributes(configuration_params)
      instance_config.created_by ||= config_created_by
      instance_config.updated_at = Time.zone.now
      instance_config.save
      instance_config
    end

    def can_populate_dependency?(instance_config, assoc_dep)
      return false if Account.current.cloned_account? && !Account.current.cloned_instance.completed?
      return true if assoc_dep
      has_dep = transform_feature_config(InstanceManagement::InstanceModulesConfiguration.instance_configurations.deep_dup).dig(configuration_name.to_s, :has_dependency)
      result = respond_to?(:compute_dependency?, true) ? compute_dependency? : instance_config.updated_at_previously_changed?
      result && has_dep
    end

    def remove_configuration?
      (respond_to?(:delete_configuration?) && delete_configuration?) || (respond_to?(:deleted) && deleted?)
    end

    def compute_dependency?
      true
    end

    def find_params(prev_ws_api_name = nil)
      {
        entity_api_name: entity_api_name,
        module_type: configuration_name,
        workspace_api_name: prev_ws_api_name || ws_api_name,
        entity_type: get_configuration_entity_type
      }
    end

    def configuration_params
      {
        entity_id: configuration_id,
        entity_type: get_configuration_entity_type,
        title: configuration_label[0, 255],
        parent_module_type: parent_config_module_type,
        parent_entity_api_name: parent_api_name,
        parent_ws_api_name: parent_ws_api_name,
        visible: im_visibility,
        required: im_required,
        created_by: try(:created_by) || User.current&.id || Account.current.system_user_from_cache&.id,
        updated_by: try(:updated_by) || User.current&.id || Account.current.system_user_from_cache&.id,
        created_at: try(:created_at),
        updated_at: try(:updated_at)
      }
    end

    def configuration_id
      id
    end

    def configuration_name
      respond_to?(:config_module_type, true) ? config_module_type : "#{self.class.name}Configuration"
    end

    def parent_config_module_type
      respond_to?(:im_parent) ? im_parent&.safe_send(:configuration_name) : nil
    end

    def parent_api_name
      respond_to?(:im_parent) ? im_parent&.entity_api_name : nil
    end

    def parent_ws_api_name
      (respond_to?(:im_parent) && im_parent) ? ws_api_name(im_parent) : nil
    end

    def configuration_label
      title
    end

    def im_visibility
      true
    end

    def im_required
      false
    end

    def entity_configuration
      Account.current.instance_configurations.find_by(entity_api_name: entity_api_name, workspace_api_name: ws_api_name, module_type: configuration_name)
    end

    def entity_configuration_by_id
      Account.current.instance_configurations.find_by(entity_id: id, workspace_api_name: ws_api_name, module_type: configuration_name)
    end

    def config_created_by
      try(:created_by) || User.current&.id
    end

    def ws_api_name(model = nil)
      model ||= self
      model = model.respond_to?(:workspace_id) ? model : (respond_to?(:im_parent) && im_parent) ? im_parent : model
      model = (model.class.name.in?(PICK_IM_DEP_ROOT_MODS) && model.respond_to?(:im_dependency_root)) ? model.im_dependency_root : model
      workspace = (model.respond_to?(:workspace_id) && model.workspace_id.present?) ? workspace_api_name(model.workspace_id) : fetch_global_workspace
      workspace.entity_api_name
    end

    def ws_id
      workspace = (respond_to?(:workspace_id) && workspace_id.present?) ? Account.current.workspaces_from_cache_by_display_ids[workspace_id] : fetch_global_workspace
      workspace.display_id
    end

    def fetch_global_workspace
      # adding logger and fall back to understand the scenario where workspace cache is returning null value
      global_workspace = Account.current.global_workspace_from_cache

      if global_workspace.blank?
        Account.current.clear_global_workspace_cache
        global_workspace = Account.current.global_workspace_from_cache
        ::Utils::TaggedLogger.info("message = global_workspace_from_cache: #{Account.current.global_workspace_from_cache.inspect}  | model = #{try(:class).inspect}}", 'CONFIG_CONCERN_WS_CACHE')
      end

      global_workspace
    end

    def workspace_api_name(workspace_id)
      # adding logger and fall back to understand the scenario where workspace cache is returning null value
      local_workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id]

      if local_workspace.blank?
        Account.current.clear_workspaces_from_cache
        local_workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id]
        ::Utils::TaggedLogger.info("message = workspaces_from_cache_by_display_ids: #{Account.current.workspaces_from_cache_by_display_ids[workspace_id].inspect}  | model = #{try(:class).inspect}}", 'CONFIG_CONCERN_WS_CACHE')
      end

      local_workspace
    end

    def set_compute_dependencies_enqueued_keys(config_id)
      redis_key = ::Itil::RedisKeys::IM_COMPUTE_DEPENDENCIES_KEY % {account_id: Account.current.id, config_id: config_id}
      BaseRedis.set_key_and_expiry_milliseconds(redis_key, true, 300)
      RequestStore.store[:skip_im_dep_comp] = true
    end

    def compute_dependencies_already_enqueued?(config_id)
      redis_key = ::Itil::RedisKeys::IM_COMPUTE_DEPENDENCIES_KEY % {account_id: Account.current.id, config_id: config_id}
      key_present = BaseRedis.key_exists?(redis_key)
      if InstanceManagement::Utils.force_comp_dep_enabled?
        BaseRedis.remove_key(redis_key)
        key_present = false
      end
      if key_present && RequestStore.store[:skip_im_dep_comp]
        Rails.logger.info("[ComputeDependenciesAlreadyEnqueued] [#{Account.current.id}] instance_config_id = #{config_id} | message = ComputeDependenciesWorker is already enqueued, hence skipping here.")
        return true
      end
      false
    end
  end
end
