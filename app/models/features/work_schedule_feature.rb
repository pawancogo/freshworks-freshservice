# frozen_string_literal: true

class WorkScheduleFeature < Features::Feature
  def trigger_post_signup_callbacks
    ServiceObjects::User::AssignWorkSchedule.new(account: account).seed_data
  end
end
