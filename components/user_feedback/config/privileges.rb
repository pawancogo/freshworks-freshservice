# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  manage_tickets do
    resource :"user_feedback/feedback", only: [:create, :show], visible_to: [:business_agent]
    resource :"user_feedback/freddy_feedback", only: [:create], visible_to: [:business_agent]
  end
end
