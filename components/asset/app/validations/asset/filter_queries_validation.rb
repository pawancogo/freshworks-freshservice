# frozen_string_literal: true
module Asset
  class FilterQueriesValidation < ApiValidation
    attr_accessor :query_hash

    validates :query_hash, data_type: {rules: Array}, array: { data_type: { rules: Hash } }
    validate :validate_query_hash
    validate :validate_query_hash_fields, if: -> { errors.blank? }

    def initialize(query)
      @account = Account.current
      @query_hash = query[:query_hash]
      asset_type_id = Cmdb::CmdbHelper::asset_type_from_query_hash(query_hash) || @account.ci_types.cloud.id
      @asset_type = Cmdb::CiType.find_from_cache({id: asset_type_id}, true)
      super(query)
    end

    private

    def validate_query_hash
      query_hash.each_with_index do |query, index|
        query_hash_validator = Asset::FilterQueryHashValidation.new(query)
        next if query_hash_validator.valid?
        error_messages = ErrorHelper.format_error(query_hash_validator.errors, query_hash_validator.error_options)
        error_messages = [error_messages] unless error_messages.is_a?(Array)
        errors.add(:"query_hash[#{index}]", message: error_messages.map { |err_msg| "#{err_msg.field}: #{err_msg.message}" }.join(' & '))
      end
    end

    def validate_query_hash_fields
      filterable_fields = Cloud::CloudConstants::DEFAULT_FILTERABLE_FIELDS + Cmdb::CmdbHelper.custom_filterable_fields(@asset_type)
      filterable_fields << Asset::AssetConstants::WORKSPACE_FIELD
      err_msg = BaseError.new(:invalid_field).message
      query_hash.each_with_index do |query, index|
        errors.add(:"query_hash#{[index]}", "condition: #{err_msg}") unless filterable_fields.include?(query[:condition])
      end
    end
  end

  class FilterQueryHashValidation < ApiValidation
    attr_accessor :condition, :operator, :value

    validates :condition, required: true, data_type: { rules: String }
    validates :operator, required: true, data_type: { rules: String }, custom_inclusion: { in: Asset::AssetConstants::WF_OPERATORS }
    validates :value, required: true
    validates :value, data_type: { rules: Array }, array: { data_type: { rules: String } }, if: -> { array_operator? }
    validates :value, data_type: { rules: String }, if: -> { !array_operator? }

    def initialize(query)
      super(query)
    end

    private

    def array_operator?
      operator == 'is_in'
    end
  end
end
