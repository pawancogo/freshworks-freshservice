module Contract::ContractConstants

	TYPE = [
		    [ :lease,    	  "cmdb.contract.lease" ,             1 ],
        [ :maintenance, "cmdb.contract.maintenance" ,       2 ],
        [ :software,   	"cmdb.contract.software_license" ,  3 ],
        [ :warranty, 'cmdb.contract.warranty', 4]
    ]

	STATUS = [
		    [ :draft,     "cmdb.contract.draft" ,          	1 ],
        [ :pending,   "cmdb.contract.pending",	        2 ],
        [ :approved,  "cmdb.contract.approved" ,       	3 ],
        [ :active,    "cmdb.contract.active" ,    	   	4 ],
        [ :expired,   "cmdb.contract.expired" ,    	   	5 ],
        [ :rejected,  "cmdb.contract.rejected" ,       	6 ],
        [ :cancelled, "cmdb.contract.cancelled" ,      	7 ],
        [ :pending_esign, "cmdb.contract.pending_esign" ,8],
        [ :esigned, "cmdb.contract.esigned" ,9],
        [ :decline_esign, "cmdb.contract.decline_esign" ,10]
    ]

  GRAY_STATUS = [:draft, :pending, :cancelled, :pending_esign]
  GREEN_STATUS = [:active, :esigned, :approved]
  RED_STATUS = [:rejected, :decline_esign, :expired]

  LICENSE_TYPE = [
    [:volume,   "cmdb.contract.volume",   3, :limited],
    [:enterprise,   "cmdb.contract.enterprise",   4, :unlimited],
    [:trial,   "cmdb.contract.trial",   6, :unlimited],
    [:open_source,  "cmdb.contract.open_source",  1, :unlimited],
    [:free,   "cmdb.contract.free",   5, :unlimited],
    [:commercial,   "cmdb.contract.commercial",   2, :limited]
  ].freeze # Reports have dependency on this constant - @Bivil


  RENEWAL_TYPE = [
    [ :renewal, "cmdb.contract.renewal", 1],
    [ :extension, "cmdb.contract.extension", 2]
  ]

  DOCUSIGN_STATUS = {:completed => "Completed", :declined => "Declined"}

  HISTORY_KEYS_BY_TOKEN = { :history => 0, :current => 1, :future => 2 }

  PRICING_MODEL = [
    [ :per_unit, "cmdb.contract.per_unit",  1],
    [ :fixed,   "cmdb.contract.fixed",    2],
    [ :one_time, "cmdb.contract.one_time",  3]
  ]
  PRICING_MODEL_KEYS_BY_TOKEN = Hash[PRICING_MODEL.map { |i| [i[0], i[2]] }]

  PRICING_MODEL_VALUES_BY_TOKEN = Hash[PRICING_MODEL.map { |i| [i[2], i[1]] }]

  PRICING_MODEL_TOKEN_BY_KEYS = Hash[PRICING_MODEL.map { |i| [i[2], i[0]] }]

  COMMON_FILTER_FIELD = :'cmdb_contract_renewals.cost'

  SOFTWARE_FIELD = :application_id
  D42_SOFTWARE_FIELD = :d42_application_id

  ALLOCATION_TYPE = {
    0 => :disabled,
    1 => :limit_users,
    2 => :limit_installs
  }.freeze

  LICENSE_TYPE_VALUES = { 1 => 'Open Source', 2 => 'Commercial', 3 => 'Volume', 4 => 'Enterprise', 5 => 'Free', 6 => 'Trial' }
  STATUS_VALUES = { 1 => 'Draft', 2 => 'Pending Approval', 3 => 'Approved', 4 => 'Active', 5 => 'Expired',
    6 => 'Rejected', 7 => 'Terminated', 8 => 'Pending Signature', 9 => 'Signed', 10 => 'Declined to sign'}

  TYPE_KEYS_BY_TOKEN = Hash[TYPE.map { |i| [i[0], i[2]] }]
  TYPE_KEYS_BY_KEY   = Hash[TYPE.map { |i| [i[2], i[1]] }]

  STATUS_KEYS_BY_TOKEN = Hash[STATUS.map { |i| [i[0], i[2]] }]
  STATUS_KEYS_BY_KEY   = Hash[STATUS.map { |i| [i[2], i[1]] }]
  STATUS_TOKENS_BY_KEY = Hash[STATUS.map { |i| [i[2], i[0]] }]

  DEFAULT_COLUMNS =  [
    [ "cmdb_contract_renewals.history_type",        'cmdb_contract_renewals.history_type',         :numeric],
    ["cmdb_contract_types.contract_type_id", 'cmdb_contract_types.contract_type_id', :numeric],
    ["cmdb_contract_renewals.end_date", 'cmdb.contract.expiry', :created_at],
    [ 'vendor_id', 'cmdb.contract.vendor', :dropdown],
    [ 'd42_vendor_id', 'cmdb.contract.vendor', :dropdown],
    [ 'group_id', 'ci_type_fields.default_group', :dropdown],
    [ 'contract_type', 'cmdb.contract.contract_type', :dropdown],
    [ 'workspace_id', 'cmdb.contract.workspace', :dropdown],
    [ 'cmdb_contract_renewals.status', 'cmdb.contract.contract_status', :dropdown],
    ['cmdb_contract_renewals.cost', 'cmdb.contract.cost', :numeric],
    ['application_id', 'cmdb.contract.software', :dropdown],
    ['d42_application_id', 'cmdb.contract.software', :dropdown]
  ]

  NOT_NULL_FIELD = :'cmdb_contract_renewals.status', :vendor_id
  NOT_NULL_FIELD_D42 = :'cmdb_contract_renewals.status', :d42_vendor_id

  def self.not_null_field
    Account.current.itam_powered_from_device42? ? NOT_NULL_FIELD_D42 : NOT_NULL_FIELD
  end

  def self.default_filter_fields
    not_null_field + [:group_id, :"cmdb_contract_renewals.end_date"]
  end
  DEFAULT_COLUMNS_CONTAINER_BY_TOKEN = Hash[DEFAULT_COLUMNS.map { |i| [i[0].to_sym, i[2]] }]
  DEFAULT_COLUMNS_KEYS_BY_TOKEN = Hash[DEFAULT_COLUMNS.map { |i| [i[0].to_sym, i[1]] }]

  NONE_OPTION = ['cmdb.items.filters.none_option', '-1'].deep_freeze

  LICENSE_TYPE_OPTIONS = Hash[LICENSE_TYPE.map { |i| [i[2], i[1] ] }].freeze
  LICENSE_TYPE_TOKEN_OPTIONS = Hash[LICENSE_TYPE.map { |i| [i[0], i[2] ] }].freeze
  UNLIMITED_LICENSE_TYPES = Hash[LICENSE_TYPE.map { |i| [i[0], i[2] ] if i[3] == :unlimited }.compact].freeze
  SUPPORTED_LICENSE_TYPES = Hash[LICENSE_TYPE.map { |i| [i[0], i[2] ] unless i[0] == :commercial }.compact].freeze

  RENEWAL_TYPE_OPTIONS = Hash[RENEWAL_TYPE.map { |i| [i[2], i[1] ] }]
  RENEWAL_TYPE_TOKEN_OPTIONS = Hash[RENEWAL_TYPE.map { |i| [i[0], i[2] ] }]

  MAXIMUM_ALLOWED_RENEWAL_ITEMS = 100
  CUSTOM_FIELD_DATA_TABLE = 'cmdb_contract_type_field_data'

  CUSTOM_FIELDS_CONSTANTS = CustomFields::Constants::CUSTOM_FIELD_PROPS

  FILTERABLE_CUSTOM_FIELD_TYPES = [CUSTOM_FIELDS_CONSTANTS[:custom_dropdown][:type], CUSTOM_FIELDS_CONSTANTS[:custom_number][:type], CUSTOM_FIELDS_CONSTANTS[:custom_date][:type]]

  def self.type_names
    Hash[TYPE.map { |i| [I18n.t(i[1]), i[2] ] }]
  end

  def self.status_names
    Hash[STATUS.map { |i| [I18n.t(i[1]), i[2]] }]
  end

  def self.status_values_sort
    Hash[status_names.sort_by { |k, _| k }].values
  end

  def self.status_for_filter_options
    dropdown_options = STATUS.map { |i| [ i[2], I18n.t(i[1]) ] }
    dropdown_options.pop(3) if Account.current.installed_app_data(Integrations::Constants::APP_NAMES[:docusign]).nil?
    dropdown_options
  end

  def self.license_type_names
    Hash[LICENSE_TYPE.map { |i| [i[2],I18n.t(i[1])] }]
  end 

  FIELD_DOM_TYPE_TO_FILTER_CONTAINER = {
    number: :numeric,
    date: :created_at,
    dropdown_blank: :dropdown
  }

  ORDER_INFO = {
      vendor:{
        table_name: 'itil_vendors',
        base_col: 'vendor_id',
        join_col: 'id',
        order_by: 'name'
      },
      type:{
        table_name: 'cmdb_contract_types',
        base_col: 'contract_type',
        join_col: 'contract_type_id',
        order_by: 'name'
      },
      status:{
        order_by: "field(status,#{status_values_sort.join(',')})"
      },
      expiry:{
        order_by: 'DATEDIFF(cmdb_contract_renewals.end_date,CURDATE())'
      },
      workspace_id: {
        table_name: 'workspaces',
        base_col: 'workspace_id',
        join_col: 'display_id',
        order_by: 'name'
      }
  }.deep_freeze

  DEFAULT_FIELDS_HASH = [
    {
      label: "Contract Name",
      name: "name",
      required: true,
      field_type: "text",
      data_type: "string",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "Description",
      name: "description",
      required: false,
      field_type: "paragraph",
      data_type: "string",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "Contract Number",
      name: "contract_number",
      required: true,
      field_type: "text",
      data_type: "string",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "Vendor",
      name: "vendor_id",
      required: true,
      field_type: "dropdown",
      data_type: "integer",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "Type",
      name: "contract_type_id",
      required: true,
      field_type: "dropdown",
      data_type: "integer",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "Visible To",
      name: "visible_to_id",
      required: false,
      field_type: "dropdown",
      data_type: "integer",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "Cost",
      name: "cost",
      required: true,
      field_type: "number",
      data_type: "decimal",
      visible_in_renewal: true,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "Approver",
      name: "approver_id",
      required: true,
      field_type: "dropdown",
      data_type: "integer",
      visible_in_renewal: true,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "Start Date",
      name: "start_date",
      required: true,
      field_type: "date",
      data_type: "datetime",
      visible_in_renewal: true,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "End Date",
      name: "end_date",
      required: true,
      field_type: "date",
      data_type: "datetime",
      visible_in_renewal: true,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "Auto Renew",
      name: "auto_renew",
      required: false,
      field_type: "checkbox",
      data_type: "boolean",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "Notify Expiry",
      name: "notify_expiry",
      required: false,
      field_type: "checkbox",
      data_type: "boolean",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "Notify Before",
      name: "notify_before",
      required: false,
      field_type: "number",
      data_type: "integer",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "Notify To",
      name: "notify_to",
      required: false,
      field_type: "Array",
      data_type: "string",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    }
  ].deep_freeze

  SOFTWARE_DEFAULT_FIELDS_HASH = [
    {
      label: "Software",
      name: "software_id",
      required: true,
      field_type: "dropdown",
      data_type: "integer",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "Billing Cycle",
      name: "billing_cycle",
      required: false,
      field_type: "dropdown",
      data_type: "string",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "License Type",
      name: "license_type",
      required: false,
      field_type: "dropdown",
      data_type: "string",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    },
    {
      label: "License Key",
      name: "license_key",
      required: false,
      field_type: "text",
      data_type: "string",
      visible_in_renewal: false,
      default_field: true,
      created_at: nil,
      updated_at: nil
    }
  ].deep_freeze

  ORDER_BY_VALUES = %w(name status type vendor expiry contract_id workspace_id).deep_freeze

  DEFAULT_ORDER_BY = :id
  DEFAULT_ORDER_TYPE = :desc
  CONTRACT_TYPES_DEFAULT_ORDER_BY = :id
  CONTRACT_TYPES_DEFAULT_ORDER_TYPE = :asc
  CONTRACT_TYPE_FIELDS_DEFAULT_ORDER_BY = :position
  CONTRACT_TYPE_FIELDS_DEFAULT_ORDER_TYPE = :asc
  CONTRACT_TYPE_FIELDS_DOM_DATA = CustomFields::Constants::CUSTOM_FIELD_PROPS.merge(custom_dropdown: { type: 1003, dom_type: :dropdown, db_column_type: :varchar_255 })

  CNTR_DEFAULT_FIELDS = %w(name description contract_number vendor_id contract_type_id visible_to_id auto_renew notify_expiry notify_before notify_to start_date end_date cost approver_id attachments workspace_id).freeze
  ID_FIELD = %w(id).freeze
  UPDATE_FIELDS = (CNTR_DEFAULT_FIELDS | ID_FIELD).freeze
  SW_TYPE_FIELDS = %w(billing_cycle software_id license_type license_key item_cost_details).freeze
  NON_SW_TYPE_FIELDS = %w(associated_asset_ids).freeze
  RENEWAL_ITEM_FIELDS = %w(item_name pricing_model cost count comments).freeze
  ASSOCIATED_ASSETS_ALLOWED_PARAMS = %w(version format id per_page page).freeze
  INVENTORY_IDS_ALLOWED_PARAMS = %w(device_id resource_id asset_id).freeze
  CONTRACT_SEARCH_PARAMS = %w(q qf)
  OPERATION_PARAMS = %w(submit-for-approval approve reject).freeze
  MOVE_WS_PARAMS = %w(workspace_id visible_to_id).freeze

  API_FIELD_MAPPING = { description_html: :description, to_emails: :notify_to, contract_id: :contract_number, contract_type: :contract_type_id, group_id: :visible_to_id, application_id: :software_id }.freeze
  MAX_NOTIFY_BEFORE = 365

  # Wrap parameters args
  WRAP_PARAMS = [:contract, exclude: [], format: [:json, :multipart_form]].freeze

  ATTRIBUTES_TO_BE_STRIPPED = %w(name description_html contract_id license_key).freeze
  VALIDATABLE_DELEGATOR_ATTRIBUTES = %w(custom_field).freeze
  BILLING_CYCLE_ID_TO_VALUE = Hash[SubscriptionPlan.billing_cycle.map { |i| [i[2], i[0]] }].merge(0 => :one_time).freeze
  MAX_COUNT_VALUE = 2147483648
  PARAMS_TO_BE_DELETED = [:item_cost_details, :associated_asset_ids].freeze
  BASE_FIELDS = %w(name description_html contract_id vendor_id contract_type group_id auto_renew notify_expiry notify_before notify_to attachments item_cost_details application_id to_emails license_type associated_asset_ids billing_cycle workspace_id).freeze
  ARRAY_FIELDS = %w( attachments to_emails associated_asset_ids).freeze
  PAST_HISTORY_TYPE_MAPPING = { history: :past }.freeze

  # Empty State Config
  EMPTY_STATE_CONFIG = {
    module: 'contract',
    moduleKey: 'contract',
	  title: 'cmdb.contract.empty_state.title',
	  desc: 'cmdb.contract.empty_state.desc',
	  img: 'itil/cmdb/contract-empty-state.svg',
	  cta: {
	    type: 'button',
	    url: '/cmdb/contracts/new',
	    text: 'cmdb.contract.empty_state.cta'
	  },
  }
end
