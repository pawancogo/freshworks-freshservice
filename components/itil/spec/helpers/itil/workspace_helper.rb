# frozen_string_literal: true

module Itil
  module WorkspaceHelper
    def workspace_setup(type, add_users_privilege = true, privileges = [])

      setup_form_fields_for_workspace(type: type)
      add_agent_to_workspace(@agent, {privilege_list: privileges | privilege_list(type)})
    end

    def privilege_list(type, action = 'create')
      (action == 'get') ? %W[view_#{type}s] : %W[manage_#{type}s create_#{type}s]
    end

    def config_item_create(options = {})
      item_type = @account.ci_types.first
      config_item = item_type.config_items.create(name: Faker::Name.name, workspace_id: options[:workspace_display_id], user_id: @agent&.id)
      config_item
    end

    def workspace_display_id
      @account.workspaces.primary_workspace.display_id
    end
  end
end
