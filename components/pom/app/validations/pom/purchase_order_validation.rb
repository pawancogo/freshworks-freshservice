class Pom::PurchaseOrderValidation < ApiValidation
  attr_accessor :name, :expected_delivery_date, :vendor_id, :shipping_address, :billing_address, :billing_same_as_shipping, :discount_percentage, :shipping_cost, :vendor_details, :tax_percentage, :status, :custom_fields, :currency_code, :conversion_rate, :po_number, :department_id, :workspace_id
  validates :name, :po_number, data_type: {
      rules: String
  },
            custom_length: {
                minimum: Pom::Constant::TITLE_MIN_LENGTH,
                maximum: Pom::Constant::TITLE_MAX_LENGTH,
                message: :too_long_too_short
            }

  validates :expected_delivery_date, data_type: { rules: String }, date_time: { only_date: true, allow_blank: true }, if: -> { @action == :create || @params.has_key?("expected_delivery_date") }
  validates :vendor_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }, if: -> {
    !Account.current.itam_powered_from_device42? || @action == :create || @params.key?("vendor_id")
  }
  validates :department_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }, if: -> { @params.key?('department_id') && (@action == :create || @action == :update) }, required: false, allow_nil: true
  validates :vendor_id, :name, :po_number, required: true, if: -> { @action == :create }
  validates :shipping_address, :billing_address, :vendor_details, data_type: {rules: String}
  validates :billing_same_as_shipping, required: true, if: -> { @action == :create }
  validates :billing_same_as_shipping, {data_type: { rules: 'Boolean' }}
  validates :shipping_address, required: true, if: -> { @action == :create || @params.has_key?("shipping_address")}
  validates :billing_address, required: true, unless: -> { billing_same_as_shipping }, if: -> { @action == :create || @params.has_key?("billing_address") }
  validates :discount_percentage,  custom_numericality: { only_integer: false, greater_than_or_equal_to: 0, message: :positive_number}
  validates :discount_percentage, custom_numericality: { only_integer: false, less_than_or_equal_to: 100, message: :invalid_discount}
  validates :tax_percentage, :shipping_cost, custom_numericality: { only_integer: false, greater_than_or_equal_to: 0, message: :positive_number}
  validates :status, custom_inclusion: { in: Pom::PurchaseOrder::status_ids.values }
  validate :validate_purchase_items
  validate :validate_billing_address
  validates :custom_fields, custom_field: { custom_fields: {
      validatable_custom_fields: proc { Account.current.purchase_order_form.custom_fields },
      required_attribute: :required,
      drop_down_choices: proc { get_choices },
      ignore_string: :allow_string_param
  }
  }
  validates :currency_code, data_type: { rules: String }, required: true, if: -> { @action == :create || @params.has_key?("currency_code")}
  validate :validate_currency_code
  validates :conversion_rate, custom_numericality: { only_integer: false, greater_than: 0, message: :greater_than_zero }
  validates :conversion_rate, required: true, if: -> { @params.has_key?("currency_code") && @action == :create && @helpdesk_currency != @currency_code}
  validates :conversion_rate, required: true, if: -> { @params.has_key?("currency_code") && @action == :update && @currency_code != @currency}
  validate :status_update
  validate :validate_line_item_edits_in_ordered_state
  validate :validate_conversion_rate
  validate :validate_po_number, if: -> { @params.key?('po_number') && (@action == :create || @action == :update) }
  validates :workspace_id, data_type: { rules: Integer, allow_nil: false }
  validate :validate_ws_id, if: -> { @action.eql?(:update) }

  CHECK_PARAMS_SET_FIELDS  = ( %w( custom_fields ) ).freeze

  def initialize(request_params, item, action)
    @action = action
    @item = item
    @params = request_params
    @helpdesk_currency = AccountConstants::CURRENCY_ISO[Account.current.currency_symbol] || Account.current.currency_symbol
    @currency = item['additional_data']['currency_code'] if @action == :update
    super(request_params, item, false)
    fill_custom_fields(request_params, item.custom_field) if item.try(:custom_field).present?
  end

  def self.get_choices
    choices_hash = Account.current.purchase_order_form.custom_dropdown_field_choices.stringify_keys!
    choices_hash.each { |k, v| choices_hash[k] = v.map(&:to_i) }
    choices_hash
  end

  private

  def status_update
    return unless @action == :update && @params[:status] && Pom::PurchaseOrder::status_ids[@item.status_id] != @params[:status]
    begin
      @params.permit(Pom::Constant::STATUS_PO_UPDATE_PERMIITED_FIELDS)
    rescue ActionController::UnpermittedParameters => e
      e.params.each do |field|
        errors.add(field, 'This field cannot be updated in status update call')
      end
    end
  end

  def validate_purchase_items
    return if @params['purchase_items'].to_a.empty?
    purchase_items_params = @params['purchase_items']
    errors.add("purchase_items", 'Purchase items should not exceed 15 items per order') if purchase_items_params.length > 15

    purchase_item_names = purchase_items_params.map { |item| item[:item_name] }

    if Account.current.itam_powered_from_device42?
      validate_item_duplicates(purchase_items_params, purchase_item_names, Pom::PurchaseOrderItem::DEVICE42_ITEM_TYPES)
    else
      validate_item_duplicates(purchase_items_params, purchase_item_names, Pom::PurchaseOrderItem::FRESHSERVICE_ITEM_TYPES)
    end

    purchase_items_params.each_with_index do |item, index|
      item_validator = Pom::PurchaseOrderItemValidation.new(item, nil, false)
      next if item_validator.valid?
      item_validator.errors.each do |error|
        attribute = "purchase_items_#{index}_#{error.attribute.to_s}".to_sym
        errors.add(attribute, error.type, **error.options)
      end
    end
  end

  def validate_item_duplicates(purchase_items_params, purchase_item_names, allowed_item_types)
    items_by_type = allowed_item_types.index_with do |item_type|
      purchase_items_params.filter_map { |item| item[:item_id] if item[:item_type] == item_type }
    end

    has_duplicates = items_by_type.any? { |_type, ids| ids.uniq.length != ids.length } ||
                     purchase_item_names.uniq.length != purchase_item_names.length

    errors.add("purchase_items", 'Duplicate purchase items') if has_duplicates
  end

  def validate_billing_address
    return if @params.has_key?(:billing_address)
    if @action == :update
      if @params.has_key?("billing_same_as_shipping") && !billing_same_as_shipping && !@item.additional_data[:billing_address]
        errors.add("billing_address", 'This field cannot be empty')
      end
    end
  end

  def validate_currency_code
    return unless !@currency_code.blank? && @currency_code.is_a?(String)
    currency = AccountConstants::CURRENCY_ISO.key(@currency_code) || @currency_code
    errors.add("currency_code", 'This currency_code is not supported') unless AccountConstants::CURRENCY_LIST.include?(currency.to_s)
  end

  def validate_conversion_rate
    return if @conversion_rate.blank? || @conversion_rate.is_a?(String)
    errors.add("conversion_rate", "Should be equal to 1 for currency_code = #{@currency_code}") if @params.has_key?("conversion_rate") && @helpdesk_currency == @currency_code && @conversion_rate != 1.0
  end

  def validate_po_number
    return if @po_number.blank? || (@action == :update && @po_number == @item.po_number)
    errors.add("po_number", "with same PO Number already exists.") if Account.current.purchase_orders.find_by(po_number: @po_number)
  end

  def validate_line_item_edits_in_ordered_state
    return unless !Current.private_api? && @action == :update && Pom::PurchaseOrder.status_ids[:ordered] == @item.status_code
    restricted_fields_in_ordered_state = %w[vendor_id vendor_details currency_code conversion_rate purchase_items discount_percentage tax_percentage shipping_cost]
    restricted_fields_in_ordered_state.each do |key|
      errors.add(key, "should not update #{key} if po is in Ordered state") if @params.key?(key)
    end
  end

  def validate_ws_id
    errors.add(:workspace_id, I18n.t('validation.invalid_ws_params', module: 'Purchase Order')) unless @item.workspace_id == workspace_id
  end
end
