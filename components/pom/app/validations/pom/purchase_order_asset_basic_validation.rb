# frozen_string_literal: true
class Pom::PurchaseOrderAssetBasicValidation < ApiValidation
  attr_accessor :name, :serial_number, :asset_tag

  validates :name, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
  validates :name, required: true
  validates :asset_tag, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validate :unique_asset_tag_and_name
  validate :unique_serial_number

  def initialize(request_params, allow_string_param = false, is_hardware, unique_default_fields)
    @is_hardware = is_hardware
    @unique_default_fields = unique_default_fields
    super(request_params, nil, allow_string_param)
  end

  def unique_asset_tag_and_name
    asset_tag_field = Account.current.ci_type_fields.find_by(name: 'asset_tag')
    error_options['asset_tag'.to_sym] = {}
    errors.add('asset_tag', 'missing_field') if asset_tag_field && asset_tag_field.required && @asset_tag.blank?
    validate_unique_tag
    validate_unique_name
  end

  def validate_unique_name
    errors.add('name', 'name is already in use') if @unique_default_fields.include?('name') && Account.current.config_items.exists?(name: @name)
  end

  def validate_unique_tag
    errors.add('asset_tag', 'asset_tag is already in use') if @asset_tag && @unique_default_fields.include?('asset_tag') && Account.current.config_items.exists?(asset_tag: @asset_tag)
  end

  def unique_serial_number
    return unless @is_hardware
    field = Account.current.ci_type_fields.where("field_type='default_serial_number'").first
    error_options['serial_number'.to_sym] = {}
    errors.add('serial_number', 'missing_field') if field.required && @serial_number.blank?
    errors.add('serial_number', 'asset_serial_number is already in use') unless @serial_number.blank? || Account.current.config_items.search_assets_by_serial_number(@serial_number).empty?
  end
end
