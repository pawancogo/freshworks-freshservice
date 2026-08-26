# frozen_string_literal: true
module Solution
  class ArticleTemplateValidation < ApiValidation
    DESCRIPTION_MIN_LENGTH = 3
    DESCRIPTION_MAX_LENGTH = 255
    attr_accessor :title, :description, :content

    validates :title, required: true, on: :create
    validates :title, data_type: { rules: String, allow_nil: false, allow_blank: false },
      custom_length: {
        maximum: Solution::Constants::TITLE_MAX_LENGTH,
        minimum: Solution::Constants::TITLE_MIN_LENGTH,
        message: :too_long_too_short
      },
      custom_format: { with: /\S/, message: :blank }
    validates :description, data_type: { rules: String, allow_nil: true },
      custom_length: {
        maximum: DESCRIPTION_MAX_LENGTH,
        minimum: DESCRIPTION_MIN_LENGTH,
        message: :too_long_too_short,
        allow_blank: true
      }
    validates :content, data_type: { rules: String, allow_nil: false, allow_blank: false }, required: true, on: :create
    validates :content, data_type: { rules: String, allow_nil: false, allow_blank: false }, required: true, on: :update, if: :content
  end
end
