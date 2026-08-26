# frozen_string_literal: true
module Cloud
  class ExportValidation < FilterValidation
    def initialize(request_params, item = nil, allow_string_param = true)
      super(request_params, item, allow_string_param)
    end

    attr_accessor :ci_type_id, :filters, :fields, :format, :ci_type, :include_subtypes, :export_mode

    validate :validate_ci_type_id
    validates :format, data_type: { rules: String, required: false, allow_nil: false }, custom_inclusion: { in: CloudConstants::EXPORT_FORMATS }
    validate :validate_filter_queries, if: -> { filters.present? && ci_type&.is_cloud? }
    validates :fields, data_type: { rules: Array, required: true }, array: { data_type: { rules: Hash } }, custom_length: { minimum: 1, message: :too_long_too_short }
    validate :validate_fields_contents, if: -> { fields.present? && errors[:field].blank? }
    validates :include_subtypes, custom_inclusion: { in: [true, false] }
    validates :export_mode, data_type: { rules: String, required: true, allow_nil: false }, custom_inclusion: { in: CloudConstants::EXPORT_MODES }

    private

    def validate_ci_type_id
      begin
        @ci_type_id = Cmdb::CmdbHelper::asset_type_from_query_hash(filters) || Account.current.ci_types.cloud.id if ci_type_id.blank?
        @ci_type = Cmdb::CiType.find_from_cache({ id: ci_type_id })
        return if @ci_type&.is_cloud?
        errors.add(:ci_type_id, :invalid_cloud_asset_type, id: ci_type_id)
      rescue ActiveRecord::RecordNotFound
        errors.add(:ci_type_id, :invalid_or_disabled_asset_type)
      end
    end

    def validate_fields_contents
      fields.each_with_index do |field, index|
        field_validator = Cloud::ExportFieldsValidation.new(field)
        next if field_validator.valid?
        error_messages = ErrorHelper.format_error(field_validator.errors, field_validator.error_options)
        error_messages = [error_messages] unless error_messages.is_a?(Array)
        errors.add(:"fields[#{index}]", message: error_messages.map { |err_msg| "#{err_msg.field}: #{err_msg.message}" }.join(' & '))
      end
    end

    def validate_filter_queries
      filter_queries_validator = Asset::FilterQueriesValidation.new({ query_hash: filters })
      return if filter_queries_validator.valid?
      errors.merge!(filter_queries_validator.errors)
    end
  end

  class ExportFieldsValidation < ApiValidation
    attr_accessor :name, :type_field_id

    validates :name, required: true, data_type: { rules: String }
    validates :type_field_id, data_type: { rules: Integer }
    validate :validate_default_field, if: -> { type_field_id.blank? && name.present? }

    def initialize(query)
      super(query)
    end

    def validate_default_field
      errors.add(:field, :invalid_default_field) if Itil::ItilModelExtension.ci_csv_headers.none? { |header| header[:value] == CloudConstants::EXPORT_FIELDS_MAP[name.to_sym] }
    end
  end
end
