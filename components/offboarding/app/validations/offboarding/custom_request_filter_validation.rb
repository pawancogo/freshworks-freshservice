# frozen_string_literal: true
module Offboarding
  class CustomRequestFilterValidation < ::FilterValidation
    include Offboarding::QueryHashValidationHelper

    attr_accessor :filter, :requester_id, :email, :updated_since, :query_hash, :name,
                  :order_by, :order_type, :visibility, :conditions, :requester, :status, :cf, :include, :include_array, :action, :query, :fallback, :module_type

    validates :requester_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validate :verify_requester, if: -> { errors[:requester_id].blank? && (requester_id || email) }
    validates :email, data_type: { rules: String }
    validates :fallback, data_type: {rules: String}, custom_inclusion: { in: ['db']}
    validate :validate_filter
    validates :updated_since, date_time: true
    validates :name, required: true, on: :create
    validates :name, data_type: { rules: String }, custom_length: { maximum: ::ApiConstants::MAX_LENGTH_STRING }

    validates :query_hash, required: true, data_type: {rules: Array}, array: { data_type: { rules: Hash } }, if: :query_hash_present?

    validates :order_by, custom_inclusion: { in: proc { |x| x.sort_field_options } }
    validates :order_type, custom_inclusion: { in: Offboarding::ApiOffboardingConstants::ORDER_TYPE }

    validates :visibility, required: true, on: :create
    validates :visibility, custom_numericality: { only_integer: true, greater_than: 0 }, custom_inclusion: { in: Admin::UserAccess::VISIBILITY_NAMES_BY_KEY.keys }

    validates :status, array: { custom_inclusion: { in: proc { |x| x.account_statuses }, ignore_string: :allow_string_param, detect_type: true } }
    validates :include, data_type: { rules: String }
    validate :validate_query_hash, if: -> { query_hash_present? && errors[:query_hash].blank? }
    validate :validate_include, if: -> { errors[:include].blank? && include }

    def validate_query_hash
      validate_request_filter_query_hash(query_hash, 'query_hash', module_type)
    end

    def initialize(request_params, item = nil, allow_string_param = true)
      @email = request_params.delete('email') if request_params.key?('email') # deleting email and replacing it with requester_id
      if @email
        @requester = requester_by_email(@email)
        request_params['requester_id'] = @requester.try(:id) if @requester
      end
      @conditions = (request_params.keys & Offboarding::ApiOffboardingConstants::INDEX_FILTER_FIELDS)
      filter_name = fetch_filter(request_params)
      @conditions = @conditions - ['filter'] + [filter_name].compact
      @query = request_params['query']
      super(request_params, item, allow_string_param)
      @status = status.to_s.split(',') if request_params.key?('status')
      @request = item if item
    end

    def verify_requester
      requester = @email ? @requester : ::Account.current.all_users.where(id: @requester_id).first
      errors.add(find_attribute, :"can't be blank") unless requester
    end

    def find_attribute
      @email ? :email : :requester_id
    end

    # if there are any filters(such as requester_id or company_id) at all in query params, fetch filter query value. else return default filter.
    def fetch_filter(request_params)
      @conditions.present? ? request_params[:filter] : 'default'
    end

    def account_statuses
      @statuses = Offboarding::Constants::STATUS.values
    end

    def validate_include
      valid_includes = Offboarding::ApiOffboardingConstants::SIDE_LOADING_PRIVATE_API
      @include_array = include.split(',').map!(&:strip)
      invalid_includes = (@include_array - valid_includes) if @include_array.present?
      return if invalid_includes.blank?
      errors.add(:include, :not_included, list: valid_includes.join(', '))
    end

    def validate_filter
      return unless filter
      return if Offboarding::Filter.default_views.any? { |f| f[:id].eql?(filter) }
      return if ::Account.current.custom_offboarding_request_filters.any? { |f| f.id == filter.to_i }
      # To do
      # return if Account.current.custom_offboarding_request_filters.my_request_filters(User.current).any? { |f| f.id == filter.to_i }
      errors.add(:filter, :invalid_filter)
    end

    def sort_field_options
      Offboarding::Filter.sort_field_options.map(&:last).map(&:to_s)
    end

    def requester_by_email(email)
      ::Account.current.user_emails.user_for_email(email)
    end

    def query_hash_present?
      !query_hash.eql?('[]')
    end
  end
end
