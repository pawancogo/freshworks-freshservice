# frozen_string_literal: true
class ImportFileValidation < ApiValidation
  attr_accessor :content, :content_updated_at, :content_file_name, :content_file_size, :content_type

  validates :content, required: true, data_type: { rules: String }
  validates :content_updated_at, required: true, data_type: { rules: Integer}
  validates :content_file_name, required: true, data_type: { rules: String }
  validates :content_file_size, required: true, numericality: { only_integer: true, greater_than: 0, less_than: 10.megabytes }
  validates :content_type, required: true, inclusion: { in: %w(text/csv) }
  validate :validate_file_type

  def initialize(request_params, module_type)
    @module_type = module_type
    super(request_params, nil, false)
  end

  private

  def validate_file_type
    begin
      parsed_content = CSVBridge.parse(Base64.decode64(content.split(',').last))
      errors.add(:content, I18n.t('imports.api_errors.csv_min_row_count')) if parsed_content.size < Import::Constants::MIN_ROW_COUNT
      # Check for maximum row count based on module type exclude header row parsed_content.size - 1
      errors.add(:content, I18n.t('imports.api_errors.csv_max_row_count')) if parsed_content.size - 1 > Import::Constants::MAX_ROW_COUNT_MODULE_MAP[@module_type.to_sym]
    rescue CSVBridge::MalformedCSVError
      errors.add(:content, I18n.t('imports.api_errors.file_type_not_supported'))
    end
  end
end
