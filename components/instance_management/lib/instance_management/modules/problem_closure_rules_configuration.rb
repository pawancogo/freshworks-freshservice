# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ProblemClosureRulesConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Config.where(account_id: Account.current.id, workspace_id: Workspace.current.display_id, config_type: Config::TYPES[:closure_rules_problem])
      end

      def export(model)
        ConfigBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(cl_rule, api_name, model_hash, import_options = {})
        cl_rule ||= scoper.new(api_name: api_name)
        cl_rule.assign_attributes(model_hash)
        cl_rule.save!
        import_result(:completed, cl_rule)
      end

      def find_configs_by_api_names(api_names)
        scoper.select { |item| api_names.include?(item.api_name) }.index_by(&:api_name)
      end

      private

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/closure_rules#problem_closure"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/closure_rules#problem_closure"
      end
    end
  end
end
