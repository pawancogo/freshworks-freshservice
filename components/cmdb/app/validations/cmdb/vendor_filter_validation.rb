class Cmdb::VendorFilterValidation < FilterValidation
  attr_accessor :name, :description, :contact_name, :email, :mobile, :phone, :address1, :address2, :country, :state, :city, :zip, :q, :product_id, :exclude_vendors
 	# validating base fields
	validates :name, required: true, if: -> { @action == "create" }
	validates :name, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
	validates :description, data_type: {rules: String, allow_nil: true}
 	# validating address fields
  validates :address1, :address2, :country, :state, :city, :zip, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :contact_name, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: Cmdb::VendorConstants::MAX_LENGTH_CONTACT_NAME }
  validates :email, data_type: { rules: String, allow_nil: true }, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :phone, :mobile, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
	validates :q, required: true, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }, if: -> { @action == "search" }
  validates :q, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 0, message: :too_long_too_short }, if: -> { @action == 'list' }
  validates :product_id, custom_numericality: { allow_nil: true, only_integer: true, ignore_string: :allow_string_param }, if: -> { @action == 'list' }
  validates :exclude_vendors, data_type: {  rules: String, allow_nil: true }, if: -> { @action == 'list' }

  def initialize(...)
    self.skip_hash_params_for_parameters = ['custom_fields']
    super(...)
  end
end 
