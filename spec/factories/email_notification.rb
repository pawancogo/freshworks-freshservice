# frozen_string_literal: true
FactoryBot.define do
  factory :email_notification, class: Itil::EmailNotification do
    notification_type { |params| params[:notification_type] }
    requester_notification { false }
    agent_notification { false }
    agent_template { Faker::Lorem.sentence }
    requester_template { Faker::Lorem.sentence }
    requester_subject_template { Faker::Lorem.word }
    agent_subject_template { Faker::Lorem.word }
    workspace_id { |params| params[:workspace_id] || Workspace.current.display_id }
  end
end
