# frozen_string_literal: true
module FormFieldConcerns
  module FormConfiguration
    extend ActiveSupport::Concern
    include ::InstanceManagement::ConfigurationConcern
    include ::InstanceManagementConcerns::ApiNameGenerator

    included do
      after_commit :populate_field_api_name, on: :create
      after_commit :populate_field_configurations, on: [:update]
      after_commit :remove_field_configurations, on: [:destroy]

      def api_name
        self.class.api_name_formator(name)
      end

      def create_field(field = {}, save_flag = true)
        field = super
        field.safe_send(:populate_configuration) if save_flag
        field
      end

      def update_field(field_id, field_details, save_flag = true)
        field = super
        field.safe_send(:handle_configuration_on_update) if save_flag
        field
      end

      private

      def can_populate_configuration?
        false
      end

      def populate_field_api_name
        fields.each do |field|
          field.safe_send(:set_api_name)
        end
        populate_field_configurations
      end

      def populate_field_configurations
        deleted_fields = fields.select(&:deleted?)
        ws_field = fields.detect(&:workspace_field?)
        updated_fields = fields - deleted_fields - (ws_field.try(:populate_configuration?) ? [] : [ws_field])
        field_model_class = Object.const_get(self.class.const_get('FIELD_CLASS'))
        Account.current.global_workspace_from_cache&.make_current
        field_model_class.bulk_handle_configuration(deleted_fields, updated_fields, config_field_module_type)
      end

      def remove_field_configurations
        InstanceManagement::InstanceConfiguration.remove_child_field_configurations(api_name,
          Account.current.global_workspace_from_cache.try(:api_name),
          safe_send(:configuration_name),
          config_field_module_type)
      end
    end
  end
end
