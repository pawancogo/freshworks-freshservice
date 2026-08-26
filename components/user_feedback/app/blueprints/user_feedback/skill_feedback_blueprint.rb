# frozen_string_literal: true
module UserFeedback
  class SkillFeedbackBlueprint < ApplicationBlueprint
    view :associated_skeleton do
    end

    view :central_skeleton do
      fields :id, :sentiment, :selected_feedback, :additional_feedback
      field :account_id do |_obj|
        Account.current&.id
      end
      field :user_id do |_obj|
        User.current&.id
      end
      field :event_timestamp do |_obj|
        Time.now.utc.iso8601(3)
      end
    end
  end
end
