# frozen_string_literal: true
module DevopsPlatform
  class ListAssociatedEntityValidation < ApiValidation
    attr_accessor :per_page, :page
    MAX_PER_PAGE = 30
    validates :page, custom_numericality: { only_integer: true, greater_than: 0, force_allow_string: true }
    validates :per_page, custom_numericality: { only_integer: true, greater_than: 0, force_allow_string: true,
      less_than_or_equal_to: MAX_PER_PAGE, custom_message: :per_page_invalid,
      message_options: { max_value: MAX_PER_PAGE } }
  end
end
