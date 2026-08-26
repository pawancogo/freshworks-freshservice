# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ProblemFieldConfiguration < ChangeFieldConfiguration
      def scoper
        Itil::ProblemField.includes([:workspace, :nested_fields, ws_field_mappings: :workspace]).where(account_id: Account.current.id, workspace_id: Workspace.current.display_id)
      end

      def find_child_config_by_api_name(child_module_type, api_name, workspace)
        case child_module_type.to_sym
        when :ItilSharedPicklistConfiguration
          Account.current.shared_picklist_value_from_cache.find {|field| field[:api_name].eql?(api_name.to_s) }&.value
        when :ProblemPicklistConfiguration
          Itil::PicklistValue.find_by(account_id: Account.current.id, api_name: api_name)&.value
        when :ProblemFieldStatusConfiguration
          workspace.problem_status_values_from_cache.find { |status| status.api_name.eql?(api_name.to_s) }&.status_id
        else
          nil
        end
      end

      private

      def import_class
        InstanceManagement::Modules::Utils::ProblemFieldImporter
      end

      def module_type
        :problem
      end
    end
  end
end
