# frozen_string_literal: true
module ReferenceForm
  class ConsolidatedFormsValidation < ApiValidation
    attr_accessor :per_page, :page, :category_id, :search_term

    validates :page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validates :per_page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param,
      less_than_or_equal_to: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page], custom_message: :per_page_invalid,
      message_options: { max_value: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page] } }
    validates :category_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param, allow_nil: true }
    validates :search_term, data_type: { rules: String, allow_nil: true }, custom_length: { minimum: ApiConstants::MIN_SUGGEST_TERM_LENGTH,
    maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }

    validate :validate_category_id

    private

    def validate_category_id
      return if !category_id
      category = Account.current.catalog_categories.find_by(id: category_id)
      errors.add(:category_id, "can't be blank") unless category
    end
  end
end
