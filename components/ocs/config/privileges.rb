# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  helpdesk_actions do
    resource :"ocs/calendar"
  end

  view_contacts do
    resource :"ocs/user", only: [:export_requesters]
  end

  manage_contacts do
    resource :"ocs/user", only: [:export_requesters, :bulk_update]
  end

  manage_agents do
    resource :"ocs/user", only: [:bulk_update, :export_agents]
  end
end
