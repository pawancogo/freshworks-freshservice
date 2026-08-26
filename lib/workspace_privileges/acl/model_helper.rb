# frozen_string_literal: true
module WorkspacePrivileges
  module Acl
    module ModelHelper
      include Authority::FreshdeskRails::ModelHelpers

      def exclude_unaccessible_privileges(privileges, user = self.user)
        return privileges if user.nil?
        privileges &= ~mask_privileges(Itil::RolesConstants::RESTRICTED_FS_AGENT_PRIVILEGES) if Account.current.er_fw_support_mode? && user.agent&.agent_type == 'fs_support'
        user.accessible_privileges(privileges, workspace)
      end
    end
  end
end
