# frozen_string_literal: true

class Solution::FoldersFilterValidation < ApiValidation
  attr_accessor :category_id, :per_page, :page, :filter, :parent_id, :dir, :sort_by

  #remove this when paginated components are introduced for category sidebar in kbase
  validates :page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validates :per_page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param,
    less_than_or_equal_to: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page], custom_message: :per_page_invalid, 
    message_options: { max_value: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page] } }, unless: :private_api?

  validates :category_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validates :parent_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }

  validates :filter, custom_inclusion: { in: %w[public all trash] }, if: -> { filter.present? }
  validates :dir, custom_inclusion: { in: %w[asc desc] }, if: -> { dir.present? }
  validate :validate_category_id

  private

  def validate_category_id
    return if !category_id
    scope = Account.current.solution_categories
    scope = scope.with_deleted if filter == 'trash' && Account.current.er_solution_soft_delete?
    category = scope.find_by(id: category_id)
    errors.add(:category_id, "can't be blank") unless category
  end
end
