# frozen_string_literal: true
module UserFeedback
  class SkillFeedback < Feedback
    include ::UtilityConcerns::CentralService

    enum parent_context_type: { ticket: 0 }


    validates :parent_context_type, presence: true

    private

    def payload_type(_operation)
      "UserFeedback::FeedbackConstants::#{parent_context_type.upcase}_SKILL_FEEDBACK".constantize
    end

    def collect_properties_v2(options = {})
      params = super(options)
      params[:central_properties]["#{parent_context_type}_id"] = parent_context_id
      params
    end
  end
end
