class Itil::CustomReports::Contract::ContractReportProperties < Itil::CustomReports::ReportProperties
	
  include Itil::CustomReports::Constants::ContractConstants
  include Itil::CustomReports::Contract::PropertiesHelper
  include Itil::CustomReports::Contract::ContractChartMetrics

  def initialize
    super({:module_type => "contract"})
  end

  DEFAULT_DATES = [[ :created_at, "custom_reports.contract.filter.filter_date.created_at", :created_at]]
  ADDITIONAL_DATES = []
  # EXTRA_DATES = [[ :license_expiry,  "custom_reports.contract.filter.filter_date.license_expiry", :license_expiry]]  
  EXTRA_DATES = []

  def fetch_filters
    @date_filter = fetch_date_filter(true)
    alter_slm_default_date_choices
    @filter_data = default_filters + redshift_filters + extra_date_filters
    @op_types = REPORTS_OPERATOR_TYPES
    @op_list  = field_translator(REPORTS_OPERATOR_LIST)
  end

  def default_filters   
    [
      { :name => -2,              :value => I18n.t('click_to_select_filter') },
      { :name => "product_id",    :value => I18n.t('custom_reports.contract.filter.product_id'),        :domtype => "one_time_ajax",  :choices => nil,                       :operatortype => "multi_select",   :fieldtype => "default_product", :url => "/itil/custom_reports/contract/fetch_option_list" },
      # { :name => "vendor_id",     :value => I18n.t('custom_reports.contract.filter.vendor_id'),          :domtype => "one_time_ajax", :choices => nil,                       :operatortype => "multi_select",   :fieldtype => "default_vendor",  :url => "/itil/custom_reports/contract/fetch_option_list" }
    ]
  end

  def redshift_filters
    [
      { :name => "purchased",   :value => I18n.t('custom_reports.contract.filter.purchased'),   :domtype => "number",   :choices => nil,  :operatortype => "comparison",   :fieldtype => "rs_purchased"},
      { :name => "available",   :value => I18n.t('custom_reports.contract.filter.available'),   :domtype => "number",   :choices => nil,  :operatortype => "comparison",   :fieldtype => "rs_available"},
      { :name => "installations",   :value => I18n.t("custom_reports.contract.filter.installations"),   :domtype => "number",   :choices => nil,  :operatortype => "comparison",   :fieldtype => "rs_installations"},
      { :name => "compliance_status", :value => I18n.t('custom_reports.contract.filter.compliance_status'), :domtype => "custom_select",   :choices => get_compliance_status,  :operatortype => "multi_select",   :fieldtype => "rs_compliance_status"}
    ]
  end

  def extra_date_filters date_set = [], filter = [] 
    future_date_fields = Itil::CustomReports::ConstantFactory.get_future_date_fields(module_type)
    between_date_range = "#{1.month.ago.strftime("%d %b %Y")} - #{Time.zone.now.strftime("%d %b %Y")}"
    EXTRA_DATES.each do |i|
      filter << { :name               => i[0].to_s,
                  :value              => I18n.t(i[1]), 
                  :fieldtype          => i[2].to_s,
                  :domtype            => "date_range",
                  :operatortype       => "date_comparison",
                  :default_date_range => between_date_range,
                  :choices            => future_date_fields.include?(i[0]) ? populate_date_choices(default_date_choice,true) : populate_date_choices(default_date_choice) 
                } 
    end
    filter
  end

  def fetch_fields
    @field_data = general_prop_fields(GENERAL_PROP_MAP + REDSHIFT_PROP_MAP)
    pre_selects = Itil::CustomReports::ConstantFactory.get_preselected_fields(module_type)
    @field_data.each{|field| field[:selected] = true if pre_selects.include?(field[:name]) }
  end

  #This method fetches both deault property fields and redshift fields
  def general_prop_fields prop_map,field_arr=[]
    prop_map.each do |prop|
      field_arr << ({
        :name       => prop[0],
        :label      => I18n.t("custom_reports.contract.field.#{prop[0]}"),
        :field_type => prop[3]
        })
    end
    field_arr
  end

  def fetch_chart_metrics 
    @chart_data = send("#{module_type}_chart_hash",custom_fields) 
  end

  def fetch_group_by_list field_arr=[]
    field_arr << {:name => "" , :label => I18n.t('none')}
    @group_by_list = field_arr + general_group_by_fields(GROUP_BY_PROP_MAP) 
  end

   def general_group_by_fields prop_map,field_arr=[]
    prop_map.each do |prop|
      field_arr << ({
        :name       => prop[0],
        :label      => I18n.t("custom_reports.contract.field.#{prop[0]}"),
        :field_type => prop[3]
        }) if [:dropdown, :date].include?prop[4]#if prop[4].eql?(:dropdown)
    end
    field_arr
  end

  def alter_slm_default_date_choices
    @date_filter.each do |date_filter|
      if date_filter[:fieldtype].present?
        if date_filter[:fieldtype].eql?("created_at")
          date_filter[:choices] =  populate_date_choices(DEFAULT_CI_TIME_PERIOD)
          date_filter[:operatortype] = "only_time_period"
        end
      end
    end
  end

end