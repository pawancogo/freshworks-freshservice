module Pom::Constant
  GENERAL_FIELDS = %w(name vendor_id expected_delivery_date shipping_address billing_address billing_same_as_shipping purchase_item_details purchase_items vendor_details tax_percentage discount_percentage shipping_cost status custom_fields currency_code conversion_rate po_number department_id currency_country country currency_separator workspace_id).freeze
  ORDER_DETAIL_FIELDS = %w(purchase_items discount_percentage shipping_cost).freeze
  ORDER_ITEM_FIELDS = %w(item_name description cost quantity item_type tax_percentage item_id id).freeze
  STATUS_PO_UPDATE_PERMIITED_FIELDS = %w(status)
  STATUS_BULK_UPDATE_FIELDS = %W(ids status)

  ADDITIONAL_INDEX_FIELDS = %w(filter include)
  INVENTORY_INDEX_FIELDS = %w(device_id part_id)
  ALLOWED_INCLUDE_PARAMS = %w(custom_fields purchase_items)

  FIELD_MAPPINGS = {custom_field: :custom_fields}.freeze
  TITLE_MAX_LENGTH = 255
  TITLE_MIN_LENGTH = 1
  MAX_PO = 100

  #order_by
  ORDER_BY_TABLE = "purchase_orders"
  DEFAULT_ORDER_BY = :created_at
  ORDER_BY_MAPPING = {
      id: "display_id",
      name: "name",
      po_number: "po_number",
      created_at: "created_at",
      status: "status_id",
      total_cost: "total_cost",
      expected_delivery_date: "expected_delivery_date"
  }.freeze

  #order_type
  DEFAULT_ORDER_TYPE = :desc
  DEFAULT_ORDER_TYPE_EXPORT = :asc
  ORDER_TYPE_MAPPING = {
      asc: "asc",
      desc: "desc"
  }.freeze

  PO_DEFAULT_FIELD_NAME_MAPPING = {
    name: 'name',
    po_number: 'po_number',
    vendor: 'vendor_id',
    expected_delivery_date: 'expected_delivery_date',
    shipping_billing_address: 'shipping_address',
    terms_and_conditions: 'cf_terms_and_conditions33',
    currency: 'currency_code',
    currency_country: 'currency_country',
    department: 'department_id',
    company: 'department_id',
    workspace_id: 'workspace_id'
  }.freeze

  PO_CUSTOM_FIELDS_ATTRIBUTES = [:id, :default, :position, :deleted, :required, :label, :placeholder, :type, :choices, :fields, :dom_type, :custom, :column_type_blob, :parent_id, :editable, :required_for_closure, :visible, :bot_question, :visible_in_portal, :visible_in_public, field_options: {}].freeze

  PO_FORM_OPTIONS = [
      [:show_approval_in_pdf, "show_approval_in_pdf", %W(latest full_history)]
  ].freeze

  PO_PERMIITED_FORM_OPTIONS = PO_FORM_OPTIONS.map { |m| m[1] }.flatten
  PO_FORM_OPTIONS_VALUES_BY_NAME = Hash[PO_FORM_OPTIONS.map { |i| [i[1], i[2]] }]
  PO_FORM_OPTIONS_NAME_BY_KEY = Hash[PO_FORM_OPTIONS.map { |i| [i[0], i[1]] }]

  APPROVAL_ICONS = {
    requested: 'public/images/purchase_order/arrow-right-circle.svg',
    approved: 'public/images/user_onboarding/ws_onboarding/green-check.svg',
    rejected: 'public/images/purchase_order/circle-reject.svg',
    cancelled: 'public/glyphs/vectors/circle-cross.svg'
  }.freeze

  APPROVAL_TYPES = {
    1 => {
      key: "all",
      value: ('fs.purchase_orders.details.approvalType.all')
    },
    2 => {
      key: "any",
      value: ('fs.purchase_orders.details.approvalType.any')
    },
    3 => {
      key: "majority",
      value: ('fs.purchase_orders.details.approvalType.majority')
    }
  }.freeze

  CURRENCY_FORMATS_CSV = 'config/country_currency.csv'
  CURRENCY_FORMATS = []
  COUNTRY_CURRENCY_HASH = {}
  DEFAULT_DECIMAL_SEPARATOR = '.'
  CURRENCY_FORMATS_PERMITTED_PARAMS = %w(continent)

  CSVBridge.foreach(CURRENCY_FORMATS_CSV, headers: true).map do |row|
    CURRENCY_FORMATS << { country_name: row[0], country_code: row[1], continent_code: row[2], currency_separator: row[3] }
    COUNTRY_CURRENCY_HASH[row[0].downcase] = row[3]
  end

  def self.general_fields
    GENERAL_FIELDS
  end
end
