# frozen_string_literal: true
class ItilFilterValidation < FilterValidation
  include FilterHelper

  attr_accessor :order_by, :requester_id, :email, :updated_since, :requester, :order_type, :conditions, :trashed, :include, :filter_name, :filter, :include_array, :change_type, :workspace_id, :ember_source, :fallback, :query, :type, :view

  VALID_FALLBACKS = %w(db)
  FALLBACK_ERROR_MESSAGE = :"Advanced query hash is not allowed/filter should be a default filter"
  QUERY_ERROR_MESSAGE = 'query is not allowed when view/filter_name is present'
  FILTER_ERROR_MESSAGE = 'view is not allowed when filter_name is passed'
  VALID_FALLBACK_ORDER_BY = ['created_at', nil]
  CHANGE_TYPE = 'CHANGE'
  ADVANCED_FILTER_MODULES = %w(CHANGE RELEASE)

  validates :requester_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validate :verify_requester, if: -> { errors[:requester_id].blank? && (requester_id || email) }
  validates :email, data_type: { rules: String }
  validates :fallback, data_type: {rules: String}, custom_inclusion: { in: VALID_FALLBACKS }, if: -> { advanced_filter_enabled? }
  validates :order_by, custom_inclusion: { in: proc { |x| x.sort_field_options } }, if: -> { private_ember_source? }
  validates :order_type, custom_inclusion: { in: ::ApiConstants::ORDER_TYPE }, if: -> { private_ember_source? }
  validates :include, data_type: { rules: String }, if: -> { private_api? }
  validate :validate_include, if: -> { errors[:include].blank? && include && private_api? }
  validate :filter_key, if: -> { view && filter_name && advanced_change_public_api? }
  validate :search_query, if: -> { query && advanced_change_public_api? }
  validates :updated_since, date_time: true
  validate :validate_filter_view
  validates :filter_name, custom_inclusion: { in: proc { |x| x.allowed_filter } }
  validates :change_type, inclusion: { in: [Itil::ApiItilConstants::LINK_TYPE_CHANGE, Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE],
                                       message: '%{value} is not a valid change_type', if: -> { change_type }}
  validates :workspace_id, custom_inclusion: { in: proc { |x| x.workspace_ids }, ignore_string: :allow_string_param, detect_type: true }, if: -> { Workspace.multi_workspace_mode? && workspace_id }
  validate :validate_fallback, if: -> { advanced_filter_enabled? && fallback && errors[:fallback].blank? }

  def initialize(request_params, item = nil, allow_string_param = true)
    @email = request_params.delete('email') if request_params.key?('email')
    if @email
      @requester = Account.current.user_emails.user_for_email(@email)
      request_params['requester_id'] = @requester.try(:id) if @requester
    end
    @conditions = (request_params.keys & Itil::ApiItilConstants::INDEX_FILTER_FIELDS)
    condition_filter = fetch_filter(request_params)
    @conditions = @conditions - ['filter_name'] + [condition_filter].compact
    @query = request_params['query']
    super(request_params, item, allow_string_param)
    @single_quote = {}
  end

  def sort_field_options
    if advanced_filter_enabled?
      context = Workspace.multi_workspace_mode? ? (Account.current.workspaces_from_cache_by_display_ids[workspace_id.to_i] || Account.current.global_workspace_from_cache) : Workspace.primary_workspace
      "#{@type.downcase.camelcase}::Filter".constantize.fetch_sort_options(context)
    else
      "#{@type.downcase.camelcase}::Filter".constantize.sort_field_options.map(&:last).map(&:to_s)
    end
  end

  def allowed_filter
    return Itil::ApiItilConstants.const_get("#{@type}_FILTER") + ['monitored_by'] if @type.eql?('PROBLEM')
    Itil::ApiItilConstants.const_get("#{@type}_FILTER")
  end

  def verify_requester
    requester = @email ? @requester : Account.current.all_users.where(id: @requester_id).first
    errors[(@email ? :email : :requester_id)] << :"can't be blank" unless requester
  end

  def fetch_filter(request_params)
    @conditions.present? ? request_params[:filter_name] : 'default'
  end

  def workspace_ids
    User.current.user_workspaces("view_#{@type.downcase.pluralize}".to_sym).map(&:display_id) | [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::WORKSPACE_DISPLAY_ID_ZERO]
  end

  def validate_include
    valid_includes = if private_ember_source?
      "::Itil::Api#{@type.downcase.camelcase}Constants::SIDE_LOADING_PRIVATE_API".constantize
    else
      ::Itil::ApiItilConstants::SIDE_LOADING_PRIVATE_API
    end
    @include_array = include.split(',').map!(&:strip)
    invalid_includes = (@include_array - valid_includes) if @include_array.present?
    return if invalid_includes.blank?
    errors.add(:include, :not_included, list: valid_includes.join(', '))
  end

  def validate_filter_view
    if Current.private_api?
      check_filter_view(filter, :filter) if filter && ember_source
    else
      check_filter_view(view, :view) if view && (type == CHANGE_TYPE)
    end
  end

  def check_filter_view(filter_view, key)
    return if "Itil::Filters::Custom#{@type.downcase.camelcase}Filter".constantize.default_field_filters.stringify_keys.key?(filter_view)
    return if Account.current.safe_send("#{@type.downcase}_filters").my_filters(User.current, "#{@type.downcase}".to_sym).any? { |f| f.id == filter_view.to_i }
    errors.add(key, "invalid_#{key}".to_sym)
  end

  def private_ember_source?
    @private_ember_source ||= Current.private_api? && ember_source
  end

  def advanced_change_public_api?
    return @advanced_change_public_api if defined?(@advanced_change_public_api)
    @advanced_change_public_api = (type == CHANGE_TYPE)
  end

  def filter_key
    errors.add(:filter, FILTER_ERROR_MESSAGE)
  end

  def search_query
    errors.add(:query, QUERY_ERROR_MESSAGE) and return if (filter_name || view).present?
    encode_single_quote
    resp = Freshquery::Runner.instance.validate_and_transform_es_query_new_arch('changeanalytics', query.to_json, true)
    return @query = decode_fql_query_param_string(resp.terms, true) if resp.valid?
    resp.errors.each { |error| errors.add(error.attribute, error.message) }
  end

  private

  def validate_fallback
    errors.add(:fallback, message: FALLBACK_ERROR_MESSAGE) unless (filter.nil? || "Itil::Filters::Custom#{@type.downcase.camelcase}Filter".constantize.default_field_filters.stringify_keys.key?(filter)) && @advanced_query_hash.blank? && VALID_FALLBACK_ORDER_BY.include?(@order_by)
  end

  def advanced_filter_enabled?
    ADVANCED_FILTER_MODULES.include?(@type)
  end
end
