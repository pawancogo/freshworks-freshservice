class AgentFilterValidation < FilterValidation
  include FilterHelper
  attr_accessor :state, :phone, :mobile, :email, :external_id, :conditions, :has_logged_in, :active, :query, :type

  validates :has_logged_in, :active, custom_inclusion: { in: ["true", "false"]}
  validates :state, custom_inclusion: { in: AgentConstants::STATES }
  validates :email, data_type: { rules: ::String  }
  validates :email, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_nil: true }

  validates :phone, :mobile, :external_id, :query, data_type: { rules: ::String }
  validates :type, data_type: { rules: ::String }, custom_inclusion: { in: ::Agent::AGENT_TYPE_NAMES }
  validate :validate_query, if: -> { query }

  def initialize(request_params)
    # Remove unwanted keys from request_params; Also remove the state filter and add the value passed as a filter
    # Refer api_filter from user.rb
    @single_quote = {}
    @conditions = (request_params.keys & AgentConstants::INDEX_FIELDS) - ['state'] + [request_params['state']].compact
    @conditions.map! do |param|
     (param.in? AgentConstants::FITLERS) ?  param = AgentConstants::FILTER_MAPPING[param][request_params[param]] : param
    end
    super(request_params, nil, true)
  end

  def validate_query
    validate_sub_string_search_query(@query) && return if @query.start_with?("~")
    # TODO: Use `QueryParamsEncoder` class to encode the query
    encode_single_quote
    encode_fql_query_param
    tquery = "(#{@query}) AND helpdesk_agent:true AND user_role:null"
    resp = Freshquery::Runner.instance.validate_and_transform_es_query_new_arch('agent', tquery.to_json, true)
    return @es_query = decode_fql_query_param_string(resp.terms) if resp.valid?
    er_msgs = resp.errors.messages
    er_msgs.each { |k, v| errors.add(k, message: dropdown_errors(v).inspect) if v.present? }
  end

  def validate_sub_string_search_query(query_param)
    @sub_string_search = true
    query_param.slice!(0)
    key_and_value_array = query_param.split(':', 2)
    # return Invalid query params, if : used in key or value OR value not enclosed by single quotes
    errors.add(:query, message: 'Invalid query format.') and return true unless key_and_value_array.size == 2 && key_and_value_array[0] =~ /^\[(.*)\]$/ && key_and_value_array[1] =~ /^(').*\1$/
    key_and_value_array[0] = key_and_value_array[0][1..- 2].strip
    query_param_hash = []
    key_and_value_array[0].split('|').each do |key|
      (errors.add(key.to_sym, message: "[:invalid_field]")) && break unless AgentConstants::ALLOWED_SUB_STRING_SEARCH.key?(key.to_sym)
      query_param_hash << "~#{AgentConstants::ALLOWED_SUB_STRING_SEARCH[key.to_sym]}:#{encode_quote_for_fs_query(key_and_value_array[1].clone)}"
    end
    return true if errors.present?
    @es_query = "#{query_param_hash.join(' OR ')} AND helpdesk_agent:true AND user_role:null"
  end
end
