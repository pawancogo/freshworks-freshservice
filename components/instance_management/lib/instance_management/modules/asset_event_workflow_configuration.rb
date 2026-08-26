# frozen_string_literal: true

module InstanceManagement
  module Modules
    class AssetEventWorkflowConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::WorkflowImportConcern

      attr_accessor :ci_type

      private

      def resolve_workflow_data(model_hash, workflow)
        return model_hash if workflow.additional_config.blank?
        if workflow.additional_config[:asset_type_id] != Admin::WorkflowsHelper::ALL_ASSETS_ID
          workflow.additional_config[:asset_type_id] = resolve(:AssetTypeConfiguration, workflow.additional_config[:asset_type_id])
          return model_hash if workflow.additional_config[:asset_type_id].blank?
          self.ci_type = Account.current.ci_types.find(workflow.additional_config[:asset_type_id])
        end
        super
      end

      def field_column_name(field)
        field.name
      end

      def module_name
        :configitem
      end

      def module_fields_list
        return [] unless ci_type

        fields = []
        Account.current.ci_type_fields.includes(:nested_fields).where(ci_type_id: ci_type.path_ids).find_each(batch_size: 300) do |field|
          fields.concat(field.nested_fields)
          fields << field
        end
        fields
      end

      def field_module_type
        :AssetTypeFieldConfiguration
      end

      def resolve_field_value(field_value, field_name)
        field = fields_list.detect { |field| field.api_name.eql?(field_name.to_s) }
        return field_value unless field.respond_to?(:field_type) && field.field_type.in?(%w[default_product default_vendor])

        if field.field_type == 'default_product'
          resolve(:ProductConfiguration, field_value)&.to_s || field_value
        else
          resolve(:VendorConfiguration, field_value)&.to_s || field_value
        end
      end

      def resolve_source_value(field_value)
        Account.current.cmdb_config_item_sources.detect { |source| source.value.eql?(field_value.to_s) }&.id || field_value
      end

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/asset_automators/#{model.id}"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/automators"
      end

      def entity_field_value_for_event(e_data, custom_nested_field)
        custom_nested_field || fields_list.detect { |field| field.api_name.eql?(e_data[:name]) }.present?
      end

      def resolve_value_for_asset(field_value, type)
        return field_value if field_value.in?(GROUP_DEFAULT_VALUE) || field_value.blank?
        class_name = Va::Constants::WF_LOOKUP_CLASS_MAPPER[type]
        model_class = ActiveRecord::Base.const_get(class_name.to_s)
        resolve(model_class.new.safe_send(:configuration_name), field_value)&.to_s || field_value
      end
    end
  end
end
