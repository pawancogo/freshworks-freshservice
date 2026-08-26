# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  # Add Privileges here
  admin_tasks do
    resource :"service_bot/msteam"
    resource :"service_bot/slack"
    resource :"service_bot/gchat"
  end

  helpdesk_actions do
    resource :"service_bot/slack", only: [:workspaces], visible_to: [:business_agent]
  end
end