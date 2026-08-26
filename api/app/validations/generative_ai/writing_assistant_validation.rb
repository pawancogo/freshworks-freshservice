# frozen_string_literal: true

module GenerativeAi
  class WritingAssistantValidation < ApiValidation
    attr_accessor :text, :context, :target_lang, :tone

    CONTENT_ENHANCER_TONES = %w[professional casual friendly].freeze
    TEXT_MAX_LENGTH = 25000
    private_constant :CONTENT_ENHANCER_TONES, :TEXT_MAX_LENGTH

    validates :tone, required: true, data_type: { rules: String }, custom_inclusion: { in: CONTENT_ENHANCER_TONES }, on: :tone_enhancer
    validates :text, required: true, data_type: { rules: String }, custom_length: { maximum: TEXT_MAX_LENGTH }
    validates :target_lang, required: true, data_type: { rules: String }
    validates :context, required: true, data_type: { rules: Hash },
      hash: {
        account_domain: { data_type: { rules: String, required: true } },
        channel_name: { data_type: { rules: String, required: true } },
        context_type: { data_type: { rules: String, required: true } },
        ti: { data_type: { rules: String, required: true } },
        user_id: { data_type: { rules: Integer, allow_nil: false, required: true} }
      }
  end
end
