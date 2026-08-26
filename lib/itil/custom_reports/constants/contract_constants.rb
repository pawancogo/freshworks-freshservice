module Itil::CustomReports::Constants::ContractConstants

  FUTURE_DATE_FIELDS = []

  FILTER_OPTIONS_AJAX = [
    [:default_product,        "/itil/custom_reports/contract/fetch_option_list",  :one_time_ajax      ],
    # [:default_vendor,       "/itil/custom_reports/contract/fetch_option_list",  :one_time_ajax      ],
  ]

  FILTER_AJAX_DOMTYPE_BY_FIELDTYPE = Hash[FILTER_OPTIONS_AJAX.map{|i| [i[0],i[2]]}]
  FILTER_AJAX_URL_BY_FIELDTYPE     = Hash[FILTER_OPTIONS_AJAX.map{|i| [i[0],i[1]]}]


  #This map includes General Properties as well as Redshift Fields
    #Same constant used during 1) Filter Pre-Transformation, 2) Filter and Field display, 3)Field Post data fetch 4) Chart metrics
    #MAP FORMAT : (filter_name VS MySQLField VS RedshiftField Vs FieldType Vs Domtype(as in yml))
    #Any change in filter name [0] or field type [3], to also be changed in default_filters and redshift_filters of CmdbReportProperties 

  GENERAL_PROP_MAP =[]

  DEFAULT_FIELD_MAP = [[:product_id,     :product_id,    :product_id,    "general_product_id", :dropdown]]

  GROUP_BY_PROP_MAP =[
    [:compliance_status, :compliance_status, :compliance_status, "rs_compliance_status", :dropdown]
  ]

  REDSHIFT_PROP_MAP =[
    [:purchased,   :purchased,   :purchased,    "rs_purchased",   :number  ],
    [:available,   :available,   :available,    "rs_available", :number  ],
    [:installations,   :installations,   :installations,      "rs_installations", :number  ],
    [:compliance_status, :compliance_status, :compliance_status,  "rs_compliance_status", :number  ]
  ]
  
  DEFAULT_DATES_MAP = [
    [:created_at,   :created_at,  :created_at,  "created_at", :date]
  ]

  OTHER_FILTERS = [
    # [:license_expiry, :license_expiry, :end_date, "general_license_expiry", :date],
    # [:vendor_id, :vendor_id, :vendor_id, "general_vendor_id", :dropdown]
  ]

  COMPLIANCE_STATUS = [
    [ :non_compliant, I18n.t("custom_reports.contract.filter.non_compliant"),        1,   '#E3686A'],
    [ :nearing_non_compliance,   I18n.t("custom_reports.contract.filter.nearing_non_compliance"),         2,   '#E9D857' ],
    [ :compliant,    I18n.t("custom_reports.contract.filter.compliant"),          3,   '#97c27a' ],
    [ :unlicenced, I18n.t("custom_reports.contract.filter.unlicenced"), 4, '#C2C2C2']
  ]

  COMPLIANCE_STATUS_MAP = Hash[COMPLIANCE_STATUS.map {|i| [i[2],i[1]] }]
  COMPLIANCE_STATUS_COLORS_BY_KEY = Hash[COMPLIANCE_STATUS.map { |i| [i[0],i[3]] }]

  #Post transform constants
  EAGER_LOAD_FIELDS = [:purchased, :available, :installations ]

  PROPETIES_MAP = GENERAL_PROP_MAP + REDSHIFT_PROP_MAP + DEFAULT_DATES_MAP

  DEFAULT_FILTER_MAP = PROPETIES_MAP + DEFAULT_FIELD_MAP + OTHER_FILTERS

  NATIVE_FIELDS_BY_ETL_FIELDS = Hash[DEFAULT_FILTER_MAP.map{|i| [i[2],i[1]]}]

  FILTER_TO_ETL_MAPPTING      = Hash[DEFAULT_FILTER_MAP.map{|i| [i[0],i[2]]}]

  PRE_SELECTED_FIELDS  = [:product_id,:purchased,:available,:installations,:compliance_status]

  #Field Type of Date Filters
  DATE_FILTERS = [:created_at]

  #stateless request formation
  CONFIG_ITEM_FILTERS = [:product_id]
  CONTRACT_FILTERS = [ :purchased ]
  FINAL_FILTERS = [:compliance_status, :available, :installations]

  ANCHORED_FIELDS = [ [:product_id, "/itil/products/", nil, :product_link_to] ]

  POST_FETCH_TRANSFORMS = []

end