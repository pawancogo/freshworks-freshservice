# frozen_string_literal: true

class Software::ApplicationFilterValidation < FilterValidation
  include FilterHelper

	attr_accessor :name, :description, :application_type, :user_id, :status, :manufacturer_id, :manufacturer_name, :directory_ref_id, :notes, :order_by, :order_type, :filter, :search_term, :ids, :status_id, :category, :sources, :source, :only_available, :label, :instance_identifier, :additional_data, :overview, :graph_data, :last_sync_date, :skip_usage_field_validation, :insights_enabled, :minimum_usage_threshold, :config_id, :discovered_view, :discovered_with_publisher, :workspace_id, :device42_id

	validates :order_by, custom_inclusion: { in: proc { |x| x.get_order_by_list } }
  validates :order_type, custom_inclusion: { in: ApiConstants::ORDER_TYPE }
	validates :ids, required: true, data_type: { rules: Array, allow_nil: false }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, custom_length: { maximum: 50, message: :array_too_long, element_type: "IDs" }, if: -> { @action == "update" && @id == "bulk" }
	validates :status_id, custom_inclusion: { in: Cmdb::Application::STATUS_CODES.keys }
  validates :category, :manufacturer_name, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long }
	validates :search_term, custom_length: { minimum: Software::ApplicationConstants::MIN_SEARCH_TERM_LENGTH, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }

	validates :name, :application_type, required: true, if: -> { @action.eql?("create") || @action.eql?("find_or_create") }
  validates :label, :source, required: true, if: -> { @action.eql?("find_or_create") }
  validates :name, :label, :instance_identifier, :config_id, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
	validates :application_type, data_type: { rules: String }, custom_inclusion: { in: Cmdb::Application::APP_TYPES.values.map { |val| val.to_s }}, if: -> { @action.eql?("create") || @action.eql?("update") || @action.eql?("find_or_create") }
	
	validates :description, :notes, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: 2000, message: :too_long }
	validates :status, data_type: {rules: String }, custom_inclusion: { in: Cmdb::Application::STATUS_CODES.values.map { |val| val.to_s.humanize(capitalize: false) } << 'needs review' }, allow_nil: true # 'needs review' status needs to be deprecated, since it is renamed as 'discovered'.  Still there to support the API usage.
	validates :user_id, :manufacturer_id, :directory_ref_id, custom_numericality: { allow_nil: true, only_integer: true, greater_than: 0 }
  validates :discovered_with_publisher, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0 }
	validates :sources, custom_length: { maximum: 10, message: :max_app_source}, data_type: { rules: Array }, array: { data_type: { rules: String }, custom_length: { maximum: 50, minimum: 1, message: :too_long_too_short } }, allow_nil: true
  validates :source, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: 50, minimum: 1, message: :too_long_too_short }
	validates :only_available, :insights_enabled, :discovered_view, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
	validates :minimum_usage_threshold, custom_numericality: { custom_message: 'This field can only contain values between 0 and 100 inclusive', only_integer: true, greater_than: -1, less_than_or_equal_to: 100, allow_nil: false, ignore_string: :allow_string_param }
  validates :device42_id, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
	
  validate :sources_xor_source, if: -> { @action.eql?('create') || @action.eql?('update') }

  # App Usage fields validation
  validates :additional_data, data_type: { rules: Hash, allow_nil: false }
  validates :overview, data_type: { rules: Array }, allow_nil: true,
      custom_length:
        { maximum: 10, element_type: 'account information',
          message: :array_too_long
        }
  validates :graph_data, data_type: { rules: Array }, allow_nil: true,
      custom_length:
        { maximum: 100, element_type: 'line items',
          message: :array_too_long
        }
  validates :last_sync_date, date_time: true
  validate :check_additional_data

  validates :workspace_id, custom_numericality: { allow_nil: true, only_integer: true }
  validates :workspace_id, required: true, custom_numericality: { allow_nil: false, only_integer: true }, if: -> { @action.eql?('create') && private_api? }
  validate :validate_filter, if: -> { filter.present? && RequestStore.read(:channel_api) }

	def initialize(request_params, item = nil, allow_string_param = true)
		super(request_params, item, allow_string_param)
	end 

	def get_order_by_list
		case @action
			when "index"
				Software::ApplicationConstants::ORDER_BY
			when "installations"
				Software::ApplicationConstants::INSTALLATIONS_ORDER_BY 
			when "licenses"
				Software::ApplicationConstants::LICENSES_ORDER_BY 
		end
	end

	def attributes_to_be_stripped
		Software::ApplicationConstants::ATTRIBUTES_TO_BE_STRIPPED
	end

  def sources_xor_source
    return unless(sources.present? && source.present?)
    errors.add(:source, :too_many_source_params, code: :too_many_source_params)
  end

  def check_additional_data
    return if additional_data.nil? || errors[:additional_data].present?
    errors.add(:additional_data, :unpermitted_fields, permitted_fields: Software::ApplicationConstants::USAGE_FIELDS.join(', ')) if (additional_data.keys - Software::ApplicationConstants::USAGE_FIELDS).present?
  end

  def validate_filter
    @query = @filter
    # TODO: Use `QueryParamsEncoder` class to encode the query
    encode_single_quote
    encode_fql_query_param
    response = Freshquery::Runner.instance.validate_and_transform_es_query_new_arch('cmdb_application', @query, true)
    response.errors.messages.each { |field_name, msgs| errors.add(field_name, msgs.join(',')) } and return if !response.valid?

    @filter = decode_fql_query_param_string(response.terms) # will be used when switching to freshquery
    validate_filter_value
  end

  def validate_filter_value
    @wf_filter = transform_filter_query # transform freshquery to hash
    validate_application_type_filter
  end

  def validate_application_type_filter
    app_types = Cmdb::Application::APP_TYPES.values.map(&:to_s)
    return if @wf_filter['application_type'].blank? || @wf_filter['application_type'].split(',').all? { |value| app_types.include?(value) }

    errors.add(:application_type, :not_included, list: app_types.join(', '))
  end

  def transform_filter_query
    filters = @query.gsub('"', '').split(/\s+OR\s+|\s+AND\s+/)
    result = Hash.new { |hash, key| hash[key] = [] }
    filters.each do |condition|
      key, value = condition.split(':').map(&:strip).map { |v| v.delete("'") }
      result[key] << value
    end
    result.transform_values { |values| values.join(',') }
  end
end
