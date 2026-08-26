# frozen_string_literal: true

module UserFeedback
  class FeedbackValidation < ::ApiValidation
    attr_accessor :sentiment, :feature_type, :metadata, :parent_context_id, :context_id, :note_id, :trace_id

    def initialize(params, item = nil, allow_string_param = false)
      super(params, item, allow_string_param)
      @parent_context_id = params[:parent_context_id] || params.dig(:metadata, :parent_context_id)
      @context_id = params[:context_id] || params.dig(:metadata, :context_id)
      @note_id = params[:note_id] || params.dig(:metadata, :note_id)
    end

    validates :feature_type,
              required: { allow_nil: false, message: :missing_field },
              custom_numericality: { only_integer: true, greater_than_or_equal_to: 0, ignore_string: :allow_string_param },
              custom_inclusion: { in: Feedback.feature_types.values,
                                  message: I18n.t('validation.invalid_feature_type'), ignore_string: :allow_string_param }

    validates :parent_context_id,
              required: { allow_nil: false, message: :missing_field },
              custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  end
end
