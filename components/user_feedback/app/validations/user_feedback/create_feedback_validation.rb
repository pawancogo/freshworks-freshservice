# frozen_string_literal: true

module UserFeedback
  class CreateFeedbackValidation < FeedbackValidation
    attr_accessor :parent_context_type

    validates :sentiment,
              data_type: { rules: String },
              required: { allow_nil: false, message: :missing_field },
              inclusion: { in: Feedback.sentiments.keys, message: I18n.t('validation.invalid_sentiment')}

    validates :metadata,
              data_type: { rules: Hash },
              required: { allow_nil: false, message: :missing_field }

    validates :parent_context_type,
              data_type: { rules: String },
              required: { allow_nil: false, message: :missing_field },
              inclusion: { in: SkillFeedback.parent_context_types.keys},
              if: :skill_suggestion?

    # for translation
    validates :parent_context_type,
              data_type: { rules: String },
              required: { allow_nil: false, message: :missing_field },
              inclusion: { in: TranslationFeedback.parent_context_types.keys },
              if: :translation?

    validates :context_id,
              required: { allow_nil: false, message: :missing_field },
              custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }

    private

    def skill_suggestion?
      feature_type.to_i.eql?(Feedback.feature_types[:skill_suggestion])
    end

    def translation?
      feature_type.to_i.eql?(Feedback.feature_types[:translation])
    end
  end
end
