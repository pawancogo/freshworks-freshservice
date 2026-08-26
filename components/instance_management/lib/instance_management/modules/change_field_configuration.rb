# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ChangeFieldConfiguration < InstanceManagement::Core::Configuration
      include Cache::Memcache::Itil::CustomField
      include InstanceManagement::Modules::Helpers::ItilFieldPopulationConfigurationHelper
      include Cache::Memcache::Itil::ItilStatus

      def scoper
        Itil::ChangeField.includes([:workspace, :nested_fields, ws_field_mappings: :workspace]).where(account_id: Account.current.id, workspace_id: Workspace.current.display_id)
      end

      def export(model)
        Itil::CustomFormFieldBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(custom_field, api_name, model_hash, import_options = {})
        model_hash[:field_options]&.deep_stringify_keys!
        set_target_workspace(model_hash, import_options[:operation_context])
        model_hash[:from_sync] = from_sync?(import_options[:operation_context])
        import_helper = import_class.new({ model_hash: model_hash, instance_configuration: self, custom_field: custom_field })
        if custom_field
          status, custom_field = import_helper.update_field
        else
          status, custom_field = import_helper.create_custom_form_field
        end
        import_result(status, custom_field)
      end

      def find_child_config_by_api_name(child_module_type, api_name, workspace)
        case child_module_type.to_sym
        when :ItilSharedPicklistConfiguration
          Account.current.shared_picklist_value_from_cache.find {|field| field[:api_name].eql?(api_name.to_s) }&.value
        when :ChangePicklistConfiguration
          Itil::PicklistValue.find_by(account_id: Account.current.id, api_name: api_name)&.value
        when :ChangeFieldStatusConfiguration
          workspace.change_status_values_from_cache.find { |status| status.api_name.eql?(api_name.to_s) }&.status_id
        else
          nil
        end
      end

      def resolve_by_shared_module_type(api_name, workspace)
        workspace.change_planning_fields_from_cache.find { |field| field.safe_send(:entity_api_name).eql?(api_name) }&.id || Account.current.change_planning_fields_from_cache.find { |field| field.safe_send(:entity_api_name).eql?(api_name) }&.id
      end

      def set_target_workspace(model_hash, operation_context)
        return unless operation_context == InstanceManagement::ConfigSet.operation_contexts[:workspace_migration]
        model_hash[:workspace_api_name] = Workspace.current.api_name
        model_hash[:ws_field_mappings].each { |mapping| mapping[:workspace_api_name] = Workspace.current.api_name }
      end

      def post_import_changes
        safe_send("clear_#{module_type}_fields_cache")
        clear_status_cache(module_type, Account.current.id)
        clear_workspace_statuses_cache(module_type)
        Workspace.current.init_configuration_cache
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Itil::#{module_type.capitalize}Field", workspace_id: Workspace.current.display_id)
        Account.current.safe_send("clear_#{module_type}_fields_from_cache")
      end

      private

      def import_class
        InstanceManagement::Modules::Utils::ChangeFieldImporter
      end

      def module_type
        :change
      end

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/form_fields/#{module_type}##{module_type}_fields"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/form_fields/#{module_type}##{module_type}_fields"
      end
    end
  end
end
