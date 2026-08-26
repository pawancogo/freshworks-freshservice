# frozen_string_literal: true
module InstanceManagement
  module Modules
    class SupervisorRuleConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Helpers::SupervisorRuleImportHelper

      def scoper
        Workspace.current.ws_supervisor_rules.order(position: :asc)
      end

      def export(model)
        VaRuleBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(supervisor_rule, api_name, model_hash, import_options = {})
        supervisor_rule ||= scoper.new( api_name: api_name )
        resolve_rule_components(model_hash[:action_data], false, :action)
        resolve_rule_components(model_hash[:filter_data], false, :condition)
        if selective_sync?
          last_position = scoper.active.last&.position || 0
          model_hash[:position] = last_position + 1
        end
        supervisor_rule.assign_attributes(model_hash)
        supervisor_rule.save!
        import_result(:completed, supervisor_rule)
      end

      def field_type
        :ticket
      end
      alias :module_name :field_type

      private

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/supervisor_rules/#{model.id}/edit"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/supervisor_rules"
      end
    end
  end
end
