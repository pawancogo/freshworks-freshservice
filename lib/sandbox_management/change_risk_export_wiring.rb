# frozen_string_literal: true

require_relative 'change_risk_value_transformer'

module SandboxManagement
  module ChangeRiskExportWiring
    def find_field_by_export_name(field_name)
      needle = field_name.to_s
      fields = fields_based_on_type
      fields.detect { |f| f.name.to_s == needle } ||
        fields.detect { |f| f.try(:column_name).to_s == needle }
    end

    def change_risk_sandbox_model_namespace_and_entity_id(root, module_type)
      if user_sandbox_marker_module_type?(module_type) && root.is_a?(Agent) &&
          root.respond_to?(:user_id) && root.user_id.present?
        [User.name, root.user_id]
      else
        [root.class.name, root.id]
      end
    end

    def user_sandbox_marker_module_type?(module_type)
      module_type.to_s == 'UserConfiguration'
    end

    def config_export_conditions_transformer
      @config_export_conditions_transformer ||= ItilBusinessRule::Services::InstanceManagement::ConfigExport::ConditionsTransformer.new(
        self,
        value_transformer_cls: ::SandboxManagement::ChangeRiskValueTransformer
      )
    end
  end
end
