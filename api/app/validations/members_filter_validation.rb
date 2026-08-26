# frozen_string_literal: true

class MembersFilterValidation < ApiValidation
  attr_accessor :page, :per_page

  validates :page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validates :per_page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param,
    less_than_or_equal_to: GroupConstants::MEMBERS_MAX_PER_PAGE, custom_message: :per_page_invalid,
    message_options: { max_value: GroupConstants::MEMBERS_MAX_PER_PAGE } }
end
