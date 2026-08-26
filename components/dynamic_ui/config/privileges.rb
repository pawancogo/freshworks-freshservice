# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  helpdesk_actions do
    resource :"dynamic_ui/preference", visible_to: [:business_agent]
  end
end
