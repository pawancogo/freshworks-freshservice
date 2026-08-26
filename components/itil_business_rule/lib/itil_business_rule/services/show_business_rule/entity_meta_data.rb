# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module ShowBusinessRule
      class EntityMetaData
        include ::LookupDataHelperMethods

        attr_reader :field_value_hash
        def initialize(field_value_hash:)
          @field_value_hash = field_value_hash
        end

        def detailed_info
          populate_entity_metadata
        end

        private

        def populate_entity_metadata
          include_workspace_details = WorkspaceStrategies::Helpers::BusinessRule.fetch(:include_workspace_details?)
          entity_meta_detail_hash = {}
          populate_all_meta_fields_data(entity_meta_detail_hash, {include_workspace_data: include_workspace_details})
          workspace_details(entity_meta_detail_hash, include_workspace_details)
          workspace_ids_details(entity_meta_detail_hash, include_workspace_details)
          entity_meta_detail_hash
        end

        def populate_all_meta_fields_data(entity_meta_detail_hash, options)
          ItilBusinessRule::Constants::META_ENTITY_FIELDS_HASH.each do |entity_name, entity_details|
            entity_ids = field_value_hash.values_at(*entity_details[:entity_keys]).compact.flatten.uniq
            entity_data = entity_metadata_for_record_ids(entity_name, entity_ids, blueprint_options: options.merge(entity_details[:options]))
            entity_details[:entity_keys].each do |key|
              entity_meta_detail_hash[key.to_sym] = entity_data.slice(*field_value_hash[key]) if field_value_hash[key].present?
            end
          end
        end

        def workspace_details(entity_meta_detail_hash, include_worksapce_details = false)
          workspace_ids = field_value_hash['workspace_id']
          return if workspace_ids.blank?

          workspaces = Workspace::Services::PublicInterface.new.load_multiple_workspaces(workspace_ids: workspace_ids)
          entity_meta_detail_hash[:workspace_id] = workspaces.each_with_object({}) do |workspace, r_hash|
            ws_details = { name: workspace.name }
            ws_details[:state] = workspace.state_name if include_worksapce_details
            r_hash[workspace.display_id] = ws_details
          end
        end

        def workspace_ids_details(entity_meta_detail_hash, include_worksapce_details = false)
          workspace_ids = field_value_hash['workspace_ids']
          return if workspace_ids.blank?

          workspaces = ::Workspace::Services::PublicInterface.new.load_multiple_workspaces(workspace_ids: workspace_ids)
          entity_meta_detail_hash[:workspace_ids] = workspaces.each_with_object({}) do |workspace, r_hash|
            ws_details = { name: workspace.name }
            ws_details[:state] = workspace.state_name if include_worksapce_details
            r_hash[workspace.display_id] = ws_details
          end
        end
      end
    end
  end
end
