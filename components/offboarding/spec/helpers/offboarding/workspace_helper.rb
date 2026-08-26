# frozen_string_literal: true

module Offboarding
  module WorkspaceHelper
    def workspace_setup(add_users_privilege = true, privileges = [])

      add_agent_to_workspace(@agent, { privilege_list: privileges | privilege_list })
    end

    def privilege_list(action = 'create')
      (action == 'get') ? %W[admin_tasks] : %W[admin_tasks]
    end
  end
end
