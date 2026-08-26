# frozen_string_literal: true
class Itil::CredentialsValidation < ApiValidation
  attr_accessor :name,  :credential_type, :credential_data
  validates :name, required: proc { |x| x.create? }, data_type: { rules: String, allow_nil: proc { |x| !x.create? } }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :credential_type, allow_nil: proc { |x| !x.create? }, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }, custom_inclusion: { in: Itil::CredentialsConstants::TYPES.keys }
  validates :credential_data, data_type: { rules: Hash, allow_nil: true }

  def initialize(request_params, item, allow_string_param = false)
    self.skip_hash_params_for_parameters = %w(credential_data oauth_token)
    super(request_params, item, allow_string_param)
  end
end
