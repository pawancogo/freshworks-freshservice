# frozen_string_literal: true

module UserFeedback
  class ShowFeedbackValidation < FeedbackValidation
    attr_accessor :user_id

    validates :user_id,
              required: { allow_nil: false, message: :missing_field },
              custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param },
              if: :skill_suggestion_feedback?

    validates :context_id, required: { allow_nil: false, message: :missing_field }

    private

    def skill_suggestion_feedback?
      feature_type.to_i.eql?(Feedback.feature_types[:skill_suggestion])
    end

    def allow_string_param
      true
    end
  end
end
