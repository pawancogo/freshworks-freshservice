# frozen_string_literal: true

class Solution::CategoryFilterValidation < ApiValidation

	#remove this when paginated components are introduced for category sidebar in kbase
  attr_accessor :per_page, :page, :filter, :dir, :sort_by

  validates :page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validates :per_page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param,
    less_than_or_equal_to: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page], custom_message: :per_page_invalid, 
    message_options: { max_value: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page] } }, unless: :private_api?
  validates :filter, custom_inclusion: { in: %w[trash] }, if: -> { filter.present? }
  validates :dir, custom_inclusion: { in: %w[asc desc] }, if: -> { dir.present? }
end