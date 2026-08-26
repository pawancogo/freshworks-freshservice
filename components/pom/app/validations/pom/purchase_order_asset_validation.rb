# frozen_string_literal: true
class Pom::PurchaseOrderAssetValidation < ApiValidation
  attr_accessor  :description, :ci_type_id, :impact, :usage_type,
                 :group_id, :user_id, :user_email, :department_id, :location_id, :agent_id, :assigned_on, :depreciation_id

  validates :ci_type_id, required: true, if: -> { @action == 'add_assets' }
  validates :user_email, data_type: { rules: String }, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_blank: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :ci_type_id, :user_id, :department_id, :location_id, :group_id, :depreciation_id, :agent_id, custom_numericality: { allow_nil: true, only_integer: true, greater_than: 0 }
  validates :impact, custom_inclusion: { in: Asset::AssetConstants::BUSINESS_IMPACT_OPTIONS }
  validates :usage_type, custom_inclusion: { in: Asset::AssetConstants::USAGE_TYPE_OPTIONS }
  validates :assigned_on, date_time: { allow_nil: true }
  validates :description, data_type: { rules: String, allow_nil: true }
  validate :validate_required_default_fields
  validate :check_for_empty_mandatory_fields
  validate :validate_each_assets
  validate :department_used_by
  validate :validate_group_agent_mapping
  validate :validate_duplicate
  validate :validate_receieved_quantity

  def initialize(request_params, allow_string_param = false)
    @current_account = Account.current
    @required_default_fields = Cmdb::CiTypeField.required_default_fields
    @unique_default_fields = Account.current.ci_type_fields.where(is_unique: true).map { |field| field.name }
    @asset = request_params['assets'][0].merge!(request_params).delete('assets')[0]
    @po_asset = request_params
    ci_type_id = request_params[:ci_type_id]
    @ci_type_fields = Cmdb::CiType.find_by(id: ci_type_id).path_field_objs
    @purchase_order = Account.current.purchase_orders.find(request_params[:po_id]) rescue nil
    super(request_params, nil, allow_string_param)
  end

  def validate_required_default_fields
    @required_default_fields.each do |field|
      field_value = @asset[field.column_name]
      next if field.field_type.eql?('default_asset_tag')
      next if !(field.column_name.eql?(:user_id) ? (@asset.key?(:user_id) || @asset.key?(:user_email)) : @asset.key?(field.column_name))
      check_for_missing_field(field) if field_value.blank?
    end
  end

  def check_for_missing_field(field)
    if field.column_name == :user_id && @asset.key?(:user_email)
      errors.add(:user_email, :missing_field)
    else
      errors.add(field.column_name.to_sym, :missing_field)
    end
  end

  def check_for_empty_mandatory_fields
    @ci_type_fields.each do |field|
      next if field.field_type.eql?('default_serial_number')
      field_value = @asset[:level_field_attributes][field.name] if @asset[:level_field_attributes]
      check_for_empty_nested_mandatory_field(field) if field.nested_field?
      errors.add(field.name.to_sym, 'missing_field') if field.required && field_value.blank?
    end
  end

  def check_for_empty_nested_mandatory_field(field)
    field.nested_fields.each do |sub_field|
      field_value = @asset[:level_field_attributes][sub_field.name] if @asset[:level_field_attributes]
      next if field.required && (@asset[:level_field_attributes].nil? || !@asset[:level_field_attributes].key?(sub_field.name))
      errors.add(field.name.to_sym, 'missing_field') if field.required && field_value.blank?
    end
  end

  def validate_each_assets
    return if @po_asset['assets'].to_a.empty?
    po_assets = @po_asset['assets']
    validate_asset_size(po_assets)
    is_hardware = Account.current.ci_types.find_by(id: @po_asset['ci_type_id']).is_hardware?
    po_assets.each_with_index do |item, index|
      asset_validation = Pom::PurchaseOrderAssetBasicValidation.new(item, false, is_hardware , @unique_default_fields)
      next if asset_validation.valid?
      asset_validation.errors.messages.each do |attribute, value_array|
        next if value_array.empty?
        add_error(index, attribute, value_array, asset_validation)
      end
    end
  end

  def validate_receieved_quantity
    po_item = product_po_item
    errors.add(:base, I18n.t('js_translations.purchase_order.quantity_exceeded')) if po_item.present? && @po_asset['assets'].size > (po_item.received - po_item.added_to_inventory)
  end

  def product_po_item
    return nil if @purchase_order.nil? || @po_asset['assets'].blank?
    product_key = @asset['level_field_attributes'].key?("product_#{@current_account.ci_types.hardware.id}") ? "product_#{@current_account.ci_types.hardware.id}" : "product_#{@current_account.ci_types.consumable.id}"
    @purchase_order.items.where(item_type_id: Pom::PurchaseOrderItem::ITEM_TYPE[:product], item_id: @asset['level_field_attributes'][product_key]).first
  end

  def add_error(index, attribute, value_array, asset_validation)
    error_options["purchase_order_asset-#{index}-#{attribute.to_s}".to_sym] = asset_validation.error_options[attribute.to_sym]
    errors.add("purchase_order_asset-#{index}-#{attribute.to_s}", value_array[0].to_s)
  end

  def department_used_by
    return if @department_id.blank? || @user_id.blank?
    return if @current_account.department_users.exists?(user_id: @user_id, department_id: @department_id)
    errors.add(:base, I18n.t('cmdb.departmet_used_by_error'))
  end

  def validate_group_agent_mapping
    errors.add('agent_id', "Assigned agent isn't a member of the group") if @group_id && @agent_id && !@current_account.agent_groups.where(user_id: @agent_id, group_id: @group_id, observer: false).exists?
  end

  def validate_duplicate
    return if @po_asset['assets'].to_a.empty?
    po_assets = @po_asset['assets']
    validate_duplicate_name(po_assets)
    validate_duplicate_tag(po_assets)
    validate_duplicate_serial_number(po_assets)
  end

  def validate_duplicate_serial_number(po_assets)
    po_assets_serial_number = po_assets.map { |x| x[:serial_number] unless x[:serial_number].blank? }.compact
    errors.add('duplicate-serial_number', 'duplicate serial_number in request') if po_assets_serial_number.length != po_assets_serial_number.uniq.length
  end

  def validate_duplicate_name(po_assets)
    po_assets_names = po_assets.map { |x| x[:name] unless x[:name].blank? }.compact
    errors.add('duplicate-name', 'duplicate name in request') if @unique_default_fields.include?('name') && po_assets_names.length != po_assets_names.uniq.length
  end

  def validate_duplicate_tag(po_assets)
    po_assets_tags = po_assets.map { |x| x[:asset_tag] unless x[:asset_tag].blank? }.compact
    errors.add('duplicate-asset_tag', 'duplicate asset_tag in request') if @unique_default_fields.include?('asset_tag') && po_assets_tags.length != po_assets_tags.uniq.length
  end

  def validate_asset_size(po_assets)
    errors.add('asset', 'It should not exceed 500 assets per request') if po_assets.length > 500
  end
end
