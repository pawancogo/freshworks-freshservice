class Software::AppCategoryFilterValidation < FilterValidation
	attr_accessor :search_term, :q, :no_of_results

	validates :search_term, :q, custom_length: { minimum: ApiConstants::MIN_SUGGEST_TERM_LENGTH, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
	validates :no_of_results, custom_numericality: { only_integer: true, greater_than: 0,  less_than_or_equal_to: ApiConstants::MAX_SUGGEST_RESULTS,
		ignore_string: :allow_string_param, custom_message: :invalid_no_of_results, message_options: { max_value: ApiConstants::MAX_SUGGEST_RESULTS}}

	def initialize(request_params, item = nil, allow_string_param = true)
		super(request_params, item, allow_string_param)
	end

end
