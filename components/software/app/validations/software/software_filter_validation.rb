# frozen_string_literal: true

class Software::SoftwareFilterValidation < FilterValidation
  attr_accessor :directory_ref_ids, :q

  validates :directory_ref_ids, data_type: { rules: Array, allow_nil: false }, array: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param } }
  validates :q, custom_length: { minimum: Software::ApplicationConstants::MIN_SEARCH_TERM_LENGTH, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }

  def initialize(request_params, item = nil, allow_string_param = true)
    super(request_params, item, allow_string_param)
  end
end
