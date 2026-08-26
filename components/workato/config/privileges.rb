# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  # Add Privileges here
  admin_tasks do
    resource :"workato/tenant"
    resource :"workato/recipe"
    resource :"workato/connection"
  end

  manage_tickets do
    resource :"workato/tenant", only: [:task_usage], visible_to: [:business_agent]
  end
end
