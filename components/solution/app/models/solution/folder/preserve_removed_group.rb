# frozen_string_literal: true
# params = {
#   "managing_group_folder_attributes": {"group_ids":[9], "id":59},
#   "group_folder_attributes":{"department_ids":nil, "group_ids":[1,2,3], "requester_group_ids":nil, "workspace_ids":nil, "access_type":2, "id":58}
# }
# portal_access_mode, portal_ids on folder (ITSM multi-portal)
module Solution
  class Folder
    class PreserveRemovedGroup
      def initialize(folder:, params:)
        @folder = folder
        @params = params
        @managing_group_folder_attributes = params[:managing_group_folder_attributes]
        @group_folder_attributes = params[:group_folder_attributes]
      end

      def call
        {
          group_access: group_accesses,
          requester_access: requester_accesses,
          applicable_to_workspace_accesses: @folder.applicable_to_workspace_accesses,
          portal_accesses: removed_portal_accesses
        }
      end

      private

      def group_accesses
        managed_by + agent_groups
      end

      def managed_by
        return [] if @managing_group_folder_attributes.nil? || @folder.manage_by_group_ids.blank?
        deleted_manage_by_group_ids = @folder.manage_by_group_ids - ( @managing_group_folder_attributes[:group_ids] || [] )
        deleted_manage_by_group_ids.present? ? @folder.managing_group_folder.group_accesses.where(group_id: deleted_manage_by_group_ids) : []
      end

      def agent_groups
        return [] if @group_folder_attributes.nil? || @folder.group_accesses.blank?
        deleted_agent_group_ids = @folder.group_accesses.map(&:group_id) - ( @group_folder_attributes[:group_ids] || [] )
        deleted_agent_group_ids.present? ? @folder.group_folder.group_accesses.where(group_id: deleted_agent_group_ids) : []
      end

      def requester_accesses
        return [] if @group_folder_attributes.nil?
        case
        when @folder.department_accesses.present?
          return department_accesses
        when @folder.requester_group_accesses.present?
          return requester_group_accesses
        when @folder.workspace_accesses.present?
          return workspace_accesses
        else
          []
        end
      end

      def department_accesses
        deleted_department_ids = @folder.department_accesses.map(&:permissible_id) - (@group_folder_attributes[:department_ids] || [])
        deleted_department_ids.present? ? @folder.department_accesses.where(permissible_id: deleted_department_ids).to_a : []
      end

      def requester_group_accesses
        deleted_requester_group_ids = @folder.requester_group_accesses.map(&:permissible_id) - (@group_folder_attributes[:requester_group_ids] || [] )
        deleted_requester_group_ids.present? ? @folder.requester_group_accesses.where(permissible_id: deleted_requester_group_ids).to_a : []
      end

      def workspace_accesses
        deleted_workspace_ids = @folder.workspace_accesses.map(&:permissible_id) - (@group_folder_attributes[:workspace_ids] || [])
        deleted_workspace_ids.present? ? @folder.workspace_accesses.where(permissible_id: deleted_workspace_ids).to_a : []
      end

      def removed_portal_accesses
        return [] unless Account.current.esm_multiple_portals_itsm?
        deleted_portal_ids = @folder.portal_accesses.map(&:portal_id) - (@params[:portal_ids] || [])
        deleted_portal_ids.present? ? @folder.portal_accesses.where(portal_id: deleted_portal_ids).to_a : []
      end
    end
  end
end
