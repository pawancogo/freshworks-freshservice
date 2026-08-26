class ContactFilterValidation < FilterValidation
  include FilterHelper
  attr_accessor :phone, :mobile, :email, :company_id, :conditions, :state, :has_logged_in, :active, :query, :include_agents, :external_id, :belongs_to_workspace_id, :workspace_id, :channel_api, :has_user_context

  validates :state, custom_inclusion: { in: ContactConstants::STATES }
  validates :has_logged_in,:active, custom_inclusion: { in: ["true", "false"]}
  validates :email, data_type: { rules: ::String }
  validates :email, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_nil: true }

  validates :phone, :mobile, :query, :external_id, data_type: { rules: ::String }
  validates :include_agents, custom_inclusion: { in: %w(true false) }
  validate :validate_query, if: -> { query }
  validate_for_account :workspace_exists?, mode: :msp, if: -> { @workspace_id_param.present? }

  def initialize(request_params, item = nil, allow_string_param = true)
    @single_quote = {}
    @conditions = (request_params.keys & ContactConstants::INDEX_FIELDS) - ['state'] + [request_params['state']].compact
    @conditions.map! do |param|
     (param.in? ContactConstants::FITLERS) ?  param = ContactConstants::FILTER_MAPPING[param][request_params[param]] : param
    end
    super(request_params, item, allow_string_param)
    @workspace_id_param = belongs_to_workspace_id || workspace_id
  end

  def validate_query
    validate_sub_string_search_query(@query) && return if @query.start_with?("~")
    # TODO: Use `QueryParamsEncoder` class to encode the query
    encode_single_quote
    encode_fql_query_param
    resp = Freshquery::Runner.instance.validate_and_transform_es_query_new_arch('user', get_query(@query).to_json, true)
    return @es_query = decode_fql_query_param_string(resp.terms) if resp.valid?
    er_msgs = resp.errors.messages
    er_msgs.each { |k, v| errors.add(k, message: dropdown_errors(v).inspect) if v.present? }
  end

  def validate_sub_string_search_query(query_param)
    @sub_string_search = true
    query_param.slice!(0)
    key_and_value_array = query_param.split(':')
    # return Invalid query params, if : used in key or value OR value not enclosed by single quotes
    errors.add(:query, message: "Invalid query format.") and return true unless key_and_value_array.size == 2 && key_and_value_array[0] =~ /^\[(.*)\]$/ && key_and_value_array[1] =~ /^(').*\1$/
    key_and_value_array[0] = key_and_value_array[0][1..- 2].strip
    query_param_hash = []
    key_and_value_array[0].split('|').each do |key|
      (errors.add(key.to_sym, message: "[:invalid_field]")) && break unless ContactConstants::ALLOWED_SUB_STRING_SEARCH.key?(key.to_sym)
      query_param_hash << "~#{ContactConstants::ALLOWED_SUB_STRING_SEARCH[key.to_sym]}:#{encode_quote_for_fs_query(key_and_value_array[1].clone)}"
    end
    return true if errors.present?
    @es_query = get_query(query_param_hash.join(" OR "))
  end

  def get_query(query)
    # for token substring search, ~(tilde) sign required and that condition should be before non-tilde condition
    if include_agents == 'true' && user_has_view_agents_privilege?
      "#{query} AND user_role:null"
    else
      "#{query} AND helpdesk_agent:false AND user_role:null"
    end
  end

  def workspace_exists?
    return if belongs_to_workspace_id.present? && belongs_to_workspace_id.to_i.zero?
    workspace = Account.current.all_ws_from_cache_by_display_id[@workspace_id_param.to_i]
    error_field = belongs_to_workspace_id.present? ? :belongs_to_workspace_id : :workspace_id
    errors.add(error_field, :invalid_id, id: @workspace_id_param) and return if workspace.blank? || workspace.archived?
  end

  private

  def user_has_view_agents_privilege?
    return User.current.privilege?(:view_agents) unless channel_api
    has_user_context ? ( User.current.privilege?(:view_agents) || User.current.privilege?(:view_ci, nil, options: {check_for_any_workspace: true}) ) : true
  end
end
