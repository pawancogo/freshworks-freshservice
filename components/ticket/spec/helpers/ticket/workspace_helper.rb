# frozen_string_literal: true

module Ticket
  module WorkspaceHelper
    def workspace_setup(add_users_privilege = true, privileges = [])
      add_agent_to_workspace(@agent, { privilege_list: privileges | privilege_list })
    end

    def privilege_list(action = 'create')
      (action == 'get') ? %W[view_tickets] : %W[manage_tickets create_tickets move_tickets]
    end
  end
end
