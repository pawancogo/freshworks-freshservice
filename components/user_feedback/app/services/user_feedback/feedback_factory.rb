# frozen_string_literal: true
module UserFeedback
  class FeedbackFactory
    def self.build(params)
      case params[:feature_type].to_i
      when Feedback.feature_types[:similar_ticket_suggestion]
        Feedback.new(params)
      when Feedback.feature_types[:skill_suggestion]
        SkillFeedback.new(params)
      when Feedback.feature_types[:translation]
        TranslationFeedback.new(params)
      else
        raise ArgumentError, "Unsupported feature_type: #{params[:feature_type]}"
      end
    end
  end
end
