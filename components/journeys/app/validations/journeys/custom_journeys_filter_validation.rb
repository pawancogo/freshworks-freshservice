# frozen_string_literal: true
module Journeys
  class CustomJourneysFilterValidation < FilterValidation
    include Journeys::QueryHashValidationHelper

    attr_accessor :filter, :query_hash, :advanced_query_hash, :name, :order_by, :order_type,
                  :visibility, :conditions, :status, :cf, :action, :query, :module_type

    delegate :present?, to: :query_hash, prefix: true
    validates :name, required: true, on: :create
    validates :name, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
    validates :query_hash, required: true, if: -> { advanced_query_hash.blank? && action != :update }
    validates :query_hash, data_type: { rules: Array }, array: { data_type: { rules: Hash } }, if: -> { query_hash_present? && advanced_query_hash.blank? }
    validates :advanced_query_hash, data_type: { rules: Hash, allow_nil: true }, hash: { all: { data_type: { rules: Array } }, any: { data_type: { rules: Array } } }
    validate :validate_advanced_query_hash_keys, if: -> { advanced_query_hash.present? && errors[:advanced_query_hash].blank? }
    validates :order_by, custom_inclusion: { in: ->(x) { x.sort_field_options } }
    validates :order_type, custom_inclusion: { in: Journeys::ApiJourneysConstants::ORDER_TYPE }
    validates :visibility, required: true, on: :create
    validates :visibility, custom_numericality: { only_integer: true, greater_than: 0 },
                          custom_inclusion: { in: Admin::UserAccess::VISIBILITY_NAMES_BY_KEY.keys }

    validate :validate_query_hash, if: -> { query_hash_present? && advanced_query_hash.blank? && errors[:query_hash].blank? }
    validate :validate_advanced_query_hash, if: -> { advanced_query_hash.present? && errors[:advanced_query_hash].blank? }
    validate :validate_filter, if: -> { filter.present? }

    def initialize(request_params, item = nil, allow_string_param = true)
      @conditions = (request_params.keys & Journeys::ApiJourneysConstants::INDEX_FILTER_FIELDS)
      filter_name = fetch_filter(request_params)
      @conditions = @conditions - ['filter'] + [filter_name].compact
      @query = request_params['query']
      @module_type = 'Journeys'
      super(request_params, item, allow_string_param)
      @status = status.to_s.split(',') if request_params.key?('status')
      @request = item if item
    end

    def validate_query_hash
      validate_request_filter_query_hash(query_hash, 'query_hash', module_type)
    end

    def validate_advanced_query_hash
      validate_adv_request_filter_query_hash(advanced_query_hash, 'advanced_query_hash', module_type)
    end

    def validate_filter
      return if Journeys::Filter.default_views.any? { |f| f[:id].eql?(filter) }
      return if Account.current.custom_journey_request_filters.any? { |f| f.id == filter.to_i }
      errors.add(:filter, :invalid_filter)
    end

    def fetch_filter(request_params)
      @conditions.present? ? request_params[:filter] : 'default'
    end

    def sort_field_options
      Journeys::Filter.sort_field_options.map(&:last).map(&:to_s)
    end

    def validate_advanced_query_hash_keys
      return unless advanced_query_hash.is_a?(Hash)
      invalid_keys = advanced_query_hash.keys - %w[all any]
      return if invalid_keys.empty?
      errors.add(:advanced_query_hash, "contains invalid keys: #{invalid_keys.join(', ')}. Only 'all' and 'any' keys are allowed.")
    end
  end
end
