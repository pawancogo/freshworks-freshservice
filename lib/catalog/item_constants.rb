module Catalog::ItemConstants
  FIELD_CLASS = {
        custom_text: { type: :custom, dom_type: "text" },
        custom_date: { type: :custom, dom_type: "date"},
        custom_paragraph: { type: :custom, dom_type: "paragraph"},
        custom_checkbox: { type: :custom, dom_type: "checkbox"},
        # :custom_bigint => { :type => :custom, :dom_type => "number"},
        :custom_dropdown => { :type => :custom, :dom_type => "dropdown"},
        :nested_field => {:type => :custom, :dom_type => "dropdown_blank"},
        :custom_number => {:type => :custom, :dom_type => "number"},
        :custom_decimal => {:type => :custom, :dom_type => "decimal"},
        custom_url: { type: :custom, dom_type: 'url' },
        custom_multi_select_dropdown: { type: :custom, dom_type: 'dropdown_blank' },
        custom_multi_lookup: { type: :custom, dom_type: 'dropdown_blank' },
        custom_static_rich_text: { type: :custom, dom_type: "static_rich_text" },
        custom_rich_text: { type: :custom, dom_type: "rich_text" }
  }
  CHARACTER_FIELDS = (1..50).collect { |n| "string_ri_#{"%02d" % n}" }
  DECIMAL_FIELDS = (1..10).collect { |n| "decimal_ri_#{"%02d" % n}" }
  DATE_FIELDS = (1..10).collect { |n| "datetime_ri_#{"%02d" % n}" }
  CHECKBOX_FIELDS = (1..25).collect { |n| "boolean_ri_#{"%02d" % n}" }
  TEXT_FIELDS = (1..10).collect { |n| "text_ri_#{"%02d" % n}" }
  INTEGER_FIELDS = (1..5).collect { |n| "integer_ri_#{"%02d" % n}" }
  BIGINTEGER_FIELDS = (1..10).collect { |n| "bigint_ri_#{"%02d" % n}" }
  RICH_TEXT_FIELDS = (1..10).collect { |n| "richtext_ri_#{"%02d" % n}" }

  CHARACTER_ADDN_FIELDS = (51..120).collect { |n| "string_ri_#{"%02d" % n}" }

  ES_FIELDS_TO_FETCH = [ CHARACTER_FIELDS, DECIMAL_FIELDS, TEXT_FIELDS, INTEGER_FIELDS, BIGINTEGER_FIELDS, CHECKBOX_FIELDS, RICH_TEXT_FIELDS ].flatten

  FIELD_COLUMN_MAPPING = {
    "text"      => [["text","dropdown"], CHARACTER_FIELDS],
    "dropdown"  => [["text","dropdown"], CHARACTER_FIELDS],
    "decimal"    => ["decimal", DECIMAL_FIELDS],
    "integer"   => ["integer", INTEGER_FIELDS],
    "number"    => ["number", BIGINTEGER_FIELDS],
    "checkbox"  => ["checkbox", CHECKBOX_FIELDS],
    "date"      => ["date", DATE_FIELDS],
    "paragraph" => ["paragraph", TEXT_FIELDS],
    "url"       => ["url", CHARACTER_FIELDS],
    "rich_text" => ["rich_text", RICH_TEXT_FIELDS]
  }
  VISIBILITY = [
          [:draft, 'Draft', 1],
          [:published, 'Published', 2],
        ]

  VISIBILITY_NAMES_BY_KEY = Hash[VISIBILITY.map { |i| [i[2], i[1]] }]
  VISIBILITY_KEYS_BY_TOKEN = Hash[VISIBILITY.map { |i| [i[0], i[2]] }]
  VISIBILITY_NAMES_BY_SYMBOL = Hash[VISIBILITY.map { |i| [i[0], i[1]] }]

  DRAFT_AND_PUBLISHED_VISIBILITY = [VISIBILITY_KEYS_BY_TOKEN[:draft], VISIBILITY_KEYS_BY_TOKEN[:published]]

  DEFAULT_CATEGORY = {:hardware => 110, :software => 120}

  REQUESTER_GROUP_VISIBILITY = {all_requesters: 1, group_level: 2}

  VISIBILITY_GROUP_TYPE = [:requester, :agent]

  REQUESTER_GROUP_VISIBILITY_BY_KEY = REQUESTER_GROUP_VISIBILITY.invert

  ITEM_TYPE = {permanent: 1, loaner: 2, software: 101, document: 102}

  ITAM_FULFILL_CONFIG_ATTRIBUTES = %i[device_type_id physicalsubtype_id hardware_model_id software_component_id].freeze

  NON_LOANER_TYPES = [ITEM_TYPE[:permanent], ITEM_TYPE[:software], ITEM_TYPE[:document]]

  ITEM_TYPE_BY_KEY = ITEM_TYPE.invert

  MINIMUM_TIME_INTERVAL = 30.minutes

  CUSTOM_DATE = "custom_date".freeze

  CUSTOM_DATE_SYM = CUSTOM_DATE.to_sym

  CUSTOM_DATE_TIME = 'custom_date_time'.freeze

  CUSTOM_DATE_TIME_SYM = CUSTOM_DATE_TIME.to_sym

  CUSTOM_BIG_NUMBER = 'custom_big_number'.freeze

  CUSTOM_BIG_NUMBER_SYM = CUSTOM_BIG_NUMBER.to_sym

  CUSTOM_STATIC_RICH_TEXT = "custom_static_rich_text".freeze

  RICH_TEXT = 'rich_text'.freeze

  BUNDLE_SEARCH_LIMIT = 50

  SERVICE_CATALOG = 'service_catalog'.freeze

  LOANER_ASSET_STATES = ['In Stock', 'In Use'].freeze

  # Catalog categories Order list
  CATEGORY_DISPLAY_SORT_ORDER = {
    az: 'a_to_z',
    custom: 'custom'
  }.freeze

  ATTACHMENT_LIMIT_MIN = 1
  ATTACHMENT_LIMIT_MAX = 10

  # Direct value error keys that just need .first called on them
  DIRECT_VALUE_ERROR_KEYS = [
    :restricted_fields_present,
    :attachment_field_invalid_file_types,
    :invalid_pre_population_field,
    :invalid_pre_population_value,
    :multiple_placeholders_not_allowed,
    :formula_field_type_immutable,
    :formula_fields_not_supported,
    :formula_field_type_not_supported,
    :expression_cannot_be_blank,
    :invalid_operand,
    :formula_field_placeholder_must_be_empty,
    :formula_field_cannot_be_mandatory,
    :field_referenced_in_formula,
    :expression_evaluation_failed,
    :expression_rate_limit,
    :expression_invalid,
    :doc_template
  ].freeze

  DEFAULT_FORMULA_FIELD_OPERANDS = %w[name category_name cost short_description delivery_time].freeze

  DEFAULT_FIELD_OPERANDS_FOR_CUSTOM_VALIDATION = %w[name category_name cost short_description estimated_delivery].freeze

  def self.agent_visibility_options
    WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope').collect { |key, value| [I18n.t("catalog.category.item.agent.#{key}"), value] }
  end

  def self.agent_visibility_by_key_options
    WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope').invert
  end

  def self.max_bundle_size
    Account.current.bundle_item_lazy_load? ? 125 : 100
  end

  def self.bundle_page_size
		Account.current.bundle_item_lazy_load? ? 25 : 40
	end

  # ((<agent workspace visibility check>) or (<agent groups visibility check>) or (<all agents visibility check>))
  AGENT_VIS_QUERY_STR_WITH_WS = <<~SQL.squish
    (
      (
        catalog_group_visibilities.group_type = ? AND
        catalog_group_visibilities.group_id IN (?)
      ) OR
      (
        catalog_group_visibilities.group_type = ? AND
        catalog_group_visibilities.group_id IN (?)
      ) OR
      catalog_items.agent_group_visibility = ?
    )
  SQL

  WS_JOIN_PLACEHOLDER = <<~SQL.squish
    INNER JOIN workspaces ON workspaces.display_id = catalog_items.workspace_id AND workspaces.account_id = ?
  SQL

  WS_CONDITION_PLACEHOLDER = <<~SQL.squish
    AND (workspaces.state != ?)
  SQL

  WS_FILTER_PLACEHOLDER = <<~SQL.squish
    AND (catalog_items.workspace_id IN (?))
  SQL
  # ESM:Cleanup
  # ((<agent groups visibility check>) or (<all agents visibility check>))
  AGENT_VIS_QUERY_STR_WITHOUT_WS = <<~SQL.squish
    (
      (
        catalog_group_visibilities.group_type = ? AND
        catalog_group_visibilities.group_id IN (?)
      ) OR
      catalog_items.agent_group_visibility = ?
    )
  SQL

  # ((<requester groups visibility check>) or (<all requesters visibility check>))
  REQ_CAT_VIS_QUERY_STR = <<~SQL.squish
    (
      (
        catalog_group_visibilities.group_type = ? AND
        catalog_group_visibilities.group_id IN (?)
      ) OR
      catalog_items.group_visibility = ?
    )
  SQL
end