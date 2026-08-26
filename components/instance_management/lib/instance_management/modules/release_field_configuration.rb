# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ReleaseFieldConfiguration < ChangeFieldConfiguration
      def scoper
        Itil::ReleaseField.includes([:workspace, :nested_fields, ws_field_mappings: :workspace]).where(account_id: Account.current.id, workspace_id: Workspace.current.display_id)
      end

      def find_child_config_by_api_name(child_module_type, api_name, workspace)
        case child_module_type.to_sym
        when :ItilSharedPicklistConfiguration
          Account.current.shared_picklist_value_from_cache.find {|field| field[:api_name].eql?(api_name.to_s) }&.value
        when :ReleasePicklistConfiguration
          Itil::PicklistValue.find_by(account_id: Account.current.id, api_name: api_name)&.value
        when :ReleaseFieldStatusConfiguration
          workspace.release_status_values_from_cache.find { |status| status.api_name.eql?(api_name.to_s) }&.status_id
        else
          nil
        end
      end

      private

      def import_class
        InstanceManagement::Modules::Utils::ReleaseFieldImporter
      end

      def module_type
        :release
      end
    end
  end
end
