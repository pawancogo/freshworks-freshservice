# frozen_string_literal: true
module Search
  module V2
    module GlobalSearchHelper
      def user_privileged_workspaces(privilege: :view_alerts, skip_check_privilege: false)
        User.current.user_workspace_display_ids_for_privileges(Array(privilege))
      end
    end
  end
end
