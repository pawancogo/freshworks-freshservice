# frozen_string_literal: true
class DepartmentFilterValidation < FilterValidation
  attr_accessor :query, :order_by
  validate :validate_query, if: -> { query }
  validates :order_by, custom_inclusion: { in: ['name'] }

  private

  def validate_query
    query_values = query.split(':', 2)
    return if query_values[0] == 'name' && query_values[1] =~ /^'.*'$/
    errors.add(:query, message: :invalid_query_format, code: :invalid_value)
  end
end
