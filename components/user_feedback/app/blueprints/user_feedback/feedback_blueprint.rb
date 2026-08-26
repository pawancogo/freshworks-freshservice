# frozen_string_literal: true
module UserFeedback
  class FeedbackBlueprint < ApplicationBlueprint
    view :feedback_details do
      fields :id,  :sentiment, :context_id, :parent_context_id
      field :feature_type do |feedback|
        Feedback.feature_types[feedback.feature_type]
      end
    end

    view :central_skeleton do
      fields :id, :sentiment, :feature_type, :account_id, :user_id, :selected_feedback, :additional_feedback
      field(:event_timestamp) { Time.now.utc.iso8601(3) }
      field :module_id do |obj|
        obj.context_id
      end
      field :module_name do |obj|
        UserFeedback::FeedbackConstants::MODULE_NAMES[obj.feature_type.to_sym]
      end
    end
  end
end
