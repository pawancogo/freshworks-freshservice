# frozen_string_literal: true

module Itil
  class Announcement
    module WorkspacesScope
      def workspaces_scope
        return scoper.none if user_workspace_ids.blank?
        scoper.where(
          item_access_mappings: {
            accessible_type: Itil::ItemAccessMapping::ACCESSIBLE_VALUE_BY_SYMBOL[:workspace],
            accessible_id: user_workspace_ids
          }
        )
      end

      def user_workspace_ids
        @_user_workspace_ids ||= @user.member_workspace_ids
      end
    end
  end
end
