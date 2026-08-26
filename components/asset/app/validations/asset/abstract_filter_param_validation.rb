# frozen_string_literal: true
module Asset
  class AbstractFilterParamValidation < FilterValidation
    attr_accessor :wf_order, :wf_order_type, :trashed, :include, :include_array, :query, :filter, :query_hash

    validates :query_hash, required: true, data_type: {rules: Array}, array: { data_type: { rules: Hash } }, if: :query_hash_present?

    validates :wf_order, :wf_order_type, required: true, data_type: { rules: String }
    validates :wf_order_type, custom_inclusion: { in: Itil::ItilFilterConstants.order_type }

    validate :valid_order_by?, if: -> { wf_order && errors[:wf_order].blank? }
    validate :validate_query_hash, if: -> { query_hash_present? && errors[:query_hash].blank? }

    def initialize(params)
      super(params, nil, true)
    end

    def filter
      raise 'Method not implemented'
    end

    def default_field_names
      []
    end

    def custom_field_names
      []
    end

    private

    def validate_query_hash
      query_hash.each_with_index do |query, index|
        query_hash_validator = ::Asset::AssetQueryHashValidation.new(query, default_field_names, custom_field_names)
        next if query_hash_validator.valid?
        message = ErrorHelper.format_error(query_hash_validator.errors, query_hash_validator.error_options)
        messages = message.is_a?(Array) ? message : [message]
        errors.add(:"#{error_key}[#{index}]", message: messages.map { |m| "#{m.field}: #{m.message}" }.join(' & '))
      end
    end

    def valid_order_by?
      _wf_order = wf_order.to_sym
      errors.add(:wf_order, :invalid_order_by) unless filter.sort_field_options.any? { |x| x[1].eql?(_wf_order) }
    end

    def query_hash_present?
      query_hash.present? && !query_hash.eql?('[]')
    end
  end
end
