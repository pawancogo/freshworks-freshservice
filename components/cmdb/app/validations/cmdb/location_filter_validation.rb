class Cmdb::LocationFilterValidation < FilterValidation

	attr_accessor :query, :name, :parent_id, :contact_name, :email, :phone, :address1, :address2, :country, :state, :city, :zip, :q, :primary

	# validating base fields
	validate :validate_query_format, if: -> { query.present? }
  validate :validate_order_by, if: -> { @order_by.present? }
	validates :name, required: true, if: -> { @action == "create" }
	validates :name, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
	validates :parent_id, custom_numericality: { allow_nil: true, only_integer: true, greater_than: 0 }
  validates :contact_name, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: Cmdb::LocationConstants::MAX_NAME_LENGTH, minimum: 1, message: :too_long_too_short }
  validates :email, data_type: { rules: String, allow_nil: true }, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :phone, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }


	# validating address fields
	validates :address1,:address2, :country, :state, :city, :zip, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
	validates :q, required: true, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }, if: -> { @action == "search_autocomplete" }
  validates :q, required: false, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }, if: ->  { %w[index hierarchy_list].include?(@action.to_s) }
  validates_for_account :primary, inclusion: { in: [true, false], message: "must be true or false" }, allow_nil: true, mode: :msp

  private

  def validate_query_format
    query_values = query.split(':', 2)
    errors.add(:query, message: :invalid_query_format, code: :invalid_value) and return if !(query_values[0] == 'name' && query_values[1] =~ /^'.*'$/)
    query_values[1] = query_values[1][1..-2] # remove surrounded single quotes
    return if query_values[1].size <= ApiConstants::MAX_LENGTH_STRING
    errors.add(:query, :too_long_too_short, current_count: query_values[1].size, element_type: 'characters', min_count: 1, max_count: ApiConstants::MAX_LENGTH_STRING)
  end

  def action(action)
    @action = action
  end

  def attributes_to_be_stripped
    Cmdb::LocationConstants::ATTRIBUTES_TO_BE_STRIPPED
  end

  def validate_order_by
    return if Cmdb::LocationConstants::ALLOWED_ORDER_BY_FIELDS.include?(@order_by)
    errors.add(:order_by, :invalid_value, code: :invalid_value)
  end
end
