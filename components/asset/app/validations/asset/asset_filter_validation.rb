# frozen_string_literal: true
class Asset::AssetFilterValidation
  def self.create(params)
    if([:components, :contracts].include?(params[:action].to_sym))
      FilterValidation.new(params, nil, true)
    elsif params["filter_type"].eql?("fulfill_fitler")
      FulfillAssetsValidation.new(params, nil, true)
    elsif params["filter_type"].eql?("loaner_filter")
      LoanerAssetsValidation.new(params, nil, true)
    elsif params["filter_type"].eql?("ticket_filter")
      FetchAssetsValidation.new(params, nil, true)
    else
      "Asset::AssetFilterValidation::#{params[:action].classify}".constantize.new(params)
    end
  end

  class Show < ApiValidation
    include Asset::AssetFilterValidationHelper

    def initialize(request_params, item = nil, allow_string_param = true)
      super(request_params, item, allow_string_param)
    end

    attr_accessor :include, :include_array, :association

    validates :include, data_type: { rules: String }
    validate :validate_include, if: -> { errors[:include].blank? && include }
    validates :association, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
  end

  class Index < FilterValidation
    include Asset::AssetFilterValidationHelper
    include FilterHelper

    def initialize(request_params, item = nil, allow_string_param = true)
      super(request_params, item, allow_string_param)
      @single_quote = {}
      @query = @filter || @query # to support v1 query validation
    end

    attr_accessor :page, :order_by, :order_type, :trashed, :include, :include_array, :query, :search, :filter, :query_hash, :workspace_id, :channel_api, :association, :asset_state, :location_id, :asset_type_id

    validates :page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param, less_than_or_equal_to: Asset::AssetConstants::MAX_PAGE_FOR_SEARCH, custom_message: :per_page_invalid, message_options: { max_value: Asset::AssetConstants::MAX_PAGE_FOR_SEARCH } }, if: -> { (query || filter || query_hash) && !Account.current.asset_filter_page_limit? && @cname != 'cloud_asset' }
    # introducing validation with higher limit for page param for feature enabled accounts
    validates :page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param, less_than_or_equal_to: Asset::AssetConstants::MAX_PAGE_FOR_SEARCH_V2, custom_message: :per_page_invalid, message_options: { max_value: Asset::AssetConstants::MAX_PAGE_FOR_SEARCH_V2 } }, if: -> { (query || filter || query_hash) && Account.current.asset_filter_page_limit? && @cname != 'cloud_asset' }
    validates :order_by, custom_inclusion: { in: Asset::AssetConstants::ORDER_BY }, if: -> { @cname != 'service' && @cname != 'cloud_asset' }
    validates :order_type, custom_inclusion: { in: ApiConstants::ORDER_TYPE }
    validates :trashed, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
    validates :include, data_type: { rules: String }
    validates :association, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
    validate :validate_include, if: -> { errors[:include].blank? && include }
    validate :validate_filter_by_db, if: -> { list_query_params_present? }
    validate :validate_search_query, if: -> { search.present? && @cname != 'service' && @cname != 'cloud_asset' }
    validate :validate_filter_query, if: -> { query.present? && !skip_fql_validation? }
    validates :workspace_id, custom_numericality: { only_integer: true, allow_nil: true, ignore_string: :allow_string_param }
    validates :asset_state, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
    validates :location_id, required: false, allow_nil: true
    validates :location_id, custom_numericality: { only_integer: true, ignore_string: :allow_string_param }, if: -> { location_id.present? && !null_value?(location_id) }
    validates :asset_type_id, custom_numericality: { only_integer: true, greater_than: 0, allow_blank: false, ignore_string: :allow_string_param }, required: false

    private

    def validate_filter_query
      validate_service_asset_type if @cname == 'service' && @filter.include?('asset_type_id')
      # TODO: Use `QueryParamsEncoder` class to encode the query
      encode_single_quote
      encode_fql_query_param
      response = Freshquery::Runner.instance.validate_and_transform_es_query_new_arch(fq_schema_type, @query, true)
      @filter = decode_fql_query_param_string(response.terms) and return if response.valid?
      if response.errors.include?(:query)
        response.errors.where(:query).each { |error| errors.add(:filter, error.type, **error.options) }
        return
      end
      response.errors.each { |error| errors.add(error.attribute, error.type, **error.options) }
    end

    def validate_service_asset_type
      filter_split = @filter.split
      location = filter_split.find_index('asset_type_id:')
      return if location.blank?
      value = JSON.parse(filter_split[location + 1])
      errors.add(:filter, :not_service_asset_type) unless Cmdb::CiType.find_from_cache({id: value.to_i}, true)&.is_services?
    end

    def validate_search_query
      @search.strip!
      errors.add(:search, :invalid_asset_search_format) and return unless search.match(/\A\"\s*[^:]+:\s*\'.+\'\s*\"\Z/)
      search_qry = search[1..-2] # search query is enclosed in double quotes.
      search_field = search_qry.split(':')[0].strip
      searchable_fields = allowed_searchable_fields
      return if allowed_searchable_fields.include?(search_field)
      errors.add(:search, :not_included, list: searchable_fields.join(','))
    end

    def fq_schema_type
      'configitem'
    end

    def allowed_searchable_fields
      fields = Cmdb::CmdbHelper::ASSET_SEARCH_API_ENTITIES.dup
      fields += Cmdb::CmdbHelper::ASSET_SEARCH_API_ADDITIONAL_ENTITIES.dup
      fields
    end
  end

  class Request < FilterValidation
    def initialize(request_params, item = nil, allow_string_param = true)
      super(request_params, item, allow_string_param)
    end

    attr_accessor :request_type

    validates :request_type, custom_inclusion: { in: Asset::AssociationHelper::REQ_ASSOC_VS_TABLE_NAME.stringify_keys.keys.map { |k| k.gsub('itil_', '') }}
  end

  class Search < FilterValidation
    def initialize(request_params, item = nil, allow_string_param = true)
      self.ids_to_exclude = request_params.delete(:ids_to_exclude).split(',') if request_params[:ids_to_exclude].is_a?(String)
      super(request_params, item, allow_string_param)
    end

    attr_accessor :ci_type_id, :q, :qf, :ids_to_exclude, :usage_type, :trashed, :sort_order

    validates :ci_type_id, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validates :ids_to_exclude, data_type: { rules: Array, allow_nil: false }, array: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }}, custom_length: { maximum: 1, message: :array_too_long, element_type: 'IDs' }
    validates :q, custom_length: { minimum: 0, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
    validates :qf, custom_inclusion: { in: Cmdb::CmdbHelper::ES_V2_DISPLAY_ORDER_VS_COL_HASH.keys.map(&:to_s) }
    validates :usage_type, custom_inclusion: { in: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.keys.map(&:to_s) }
    validates :sort_order, custom_inclusion: { in: ApiConstants::ORDER_TYPE }
    validates :trashed, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
  end

  class FetchAssetsValidation < FilterValidation
    def initialize(request_params, item = nil, allow_string_param = true)
      super(request_params, item, allow_string_param)
    end

    attr_accessor :ticket_id, :requester_id, :ci_type_id, :search_term, :order_by, :order_type
    validates :ticket_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validates :requester_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validates :ci_type_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validates :search_term, data_type: { rules: String, allow_nil: false }, custom_length: { minimum: ApiConstants::MIN_SUGGEST_TERM_LENGTH,
      maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
    validates :order_by, custom_inclusion: { in: Asset::AssetConstants::FULFILL_ORDER_BY }
    validates :order_type, custom_inclusion: { in: ApiConstants::ORDER_TYPE }
  end

  class FulfillAssetsValidation < FilterValidation
    def initialize(request_params, item = nil, allow_string_param = true)
      super(request_params, item, allow_string_param)
    end

    attr_accessor :ticket_id, :product_id, :ci_type_id, :search_term, :order_by, :order_type

    validates :ticket_id, :ci_type_id, required: :true, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validates :product_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validates :search_term, data_type: { rules: String, allow_nil: false }, custom_length: { minimum: ApiConstants::MIN_SUGGEST_TERM_LENGTH,
      maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
    validates :order_by, custom_inclusion: { in: Asset::AssetConstants::FETCH_ASSETS_ORDER_BY }
    validates :order_type, custom_inclusion: { in: ApiConstants::ORDER_TYPE }
  end

  class LoanerAssetsValidation < FilterValidation
    def initialize(request_params, item = nil, allow_string_param = true)
      super(request_params, item, allow_string_param)
    end

    attr_accessor :ticket_id, :search_term

    validates :ticket_id, required: :true, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }

    validates :search_term, data_type: { rules: String, allow_nil: false }, custom_length: { minimum: ApiConstants::MIN_SUGGEST_TERM_LENGTH,
      maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
  end

  class Hierarchy < FilterValidation
    def initialize(request_params, item = nil, allow_string_param = true)
      super(request_params, item, allow_string_param)
    end

    attr_accessor :asset_type_id, :include_array, :order_by, :association

    validates :order_by, custom_inclusion: { in: Asset::AssetConstants::ORDER_BY }
    validates :association, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
    validates :asset_type_id, required: :true, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  end
end
