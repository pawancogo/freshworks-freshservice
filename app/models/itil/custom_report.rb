class Itil::CustomReport < ApplicationRecord
  include ::SearchConcerns::EsIndex
  include Itil::Search::CustomReportsElasticSearchMethods
  include Itil::SaveModelChanges
  include Search::ElasticSearchIndex
  include Itil::CustomReports::Constants::ReportConstants
  include Itil::CustomReports::Utils::LabelTransformer
  include SanitizeSerializeValues

  self.table_name = "itil_custom_reports"
  
  belongs_to_account
  belongs_to :user, class_name: "User"

  has_many :scheduled_tasks, class_name: 'Helpdesk::ScheduledTask', as: :schedulable, dependent: :destroy

  xss_sanitize  only: [:name,:description], plain_sanitizer: [:name,:description]

  serialize :filter_hash
  serialize :attributes_list
  serialize :chart_metrics
  
  validates_presence_of :name, :module_type
  validates_uniqueness_of :name, scope: [:account_id,:module_type]

  scope :filter_by_modules, ->(account_id, module_types) {
    where(["account_id = ? and itil_custom_reports.module_type in (?) ", account_id, module_types])
    .order("is_default desc, created_at")
  }
  # added for default ticket reports
  attr_accessor :path
  attr_accessor :is_old_report


  def module_name
    MODULE_NAME_BY_KEY[self.module_type]
  end

  def self.get_module_name_by_key
    Hash[featured_report_modules.map { |i| [i[0], i[1]] }]
  end

  def self.get_module_key_by_name
    Hash[featured_report_modules.map { |i| [i[1], i[0]] }]
  end

  def self.featured_report_modules
    MODULE.select {|m| Account.current.features_included?(MODULE_VS_FEATURE[m[1]]) \
      && user_has_report_module_privilege?(m[1]) 
    }
  end

  def self.user_has_report_module_privilege?(mod)
    User.current.present? && MODULES_VS_PRIVILEGES[mod].detect {|privilege| 
      User.current.privilege?(privilege)
    }.present?
  end

  def self.msp_content_change(key, key_is_msp, msp_enabled)
    (msp_enabled and key_is_msp) ? "#{key}_msp" : key
  end

  def self.add_default_ticket_reports?
    Account.current.features_included?(:business_hours) && user_has_report_module_privilege?("default_ticket")
  end

  def self.get_featured_default_ticket_reports
    required_features = FEATURE_TICKET_DEFAULT_REPORTS.keys
    reports = []
    msp_enabled = Account.current.features_included?(:msp_plugin)
    required_features.each {|feature|
      if Account.current.features_included?(feature)
        FEATURE_TICKET_DEFAULT_REPORTS[feature].each {|featured_report|
          next if is_hidden_report?(featured_report[0])
          reports << [I18n.t(msp_content_change(featured_report[0], featured_report[4], msp_enabled)),
                      featured_report[1],
                      I18n.t(msp_content_change(featured_report[2], featured_report[4], msp_enabled))] if featured_report[3].nil? or featured_report[3].call
        } #featured_report[3] can be nil/true/false -> privilege check
      end
    }
    reports
  end

  def self.is_hidden_report?(report_name)
     hidden_reports = $redis_reports.get(Redis::RedisKeys::HIDE_REPORTS_KEY % {account_id: Account.current.id})
     return COMPARISON_REPORTS.include?(report_name) unless hidden_reports
     return hidden_reports.include?(report_name)
  end

  def evaluate_for_custom_field args, bool_result = false
    if module_name.eql?("cmdb") && args[:ci_type_id].present? #Handling CI Type delete
      bool_result = evaluate_cmdb_report(args)
    else
      cust_field = args[:custom_field_name]
      result1 = evaluate_object(filter_hash,cust_field)
      result2 = evaluate_table_group_by(cust_field) 
      result3 = evaluate_object(attributes_list[:attr_list],cust_field)
      result4 = evaluate_chart_metrics(cust_field)
      bool_result = result1 || result2 || result3 || result4
    end
    bool_result
  end

  def to_esv2_json
    as_json(root: false,
            tailored_json: true,
            methods: [:module_name],
            only: [:account_id, :created_at, :description, :is_default, :module_type, :name, :updated_at, :user_id]
            ).to_json
  end
  
  def translate_attributes_list
    send("translate_#{module_name}_table_headers",attributes_list)
  end

   #Added for Service Catalog Reports
  def is_service_catalog_export?
    sr_default_fields = Itil::CustomReports::Constants::TicketConstants::SR_FIELDS_TYPE
    group_by_attr = self.attributes_list[:group_by][:field_type]  if self.attributes_list[:group_by].present?  
    @is_service_catalog_export ||= (self.attributes_list[:attr_list].detect do |f|
      (f.key?(:sr_item_id) || sr_default_fields.include?(f[:field_type]))  && !group_by_attr.eql?(f[:field_type])
    end).present?
  end

  def export(params)
    export_format = params[:export_format] || params[:format]
    if is_service_catalog_export? && export_format.eql?("xls")
      HelpdeskReports::Export::Itil::ServiceCatalogXlsExporter.new(params).export
    else
      Itil::CustomReports::Constants::ReportConstants::EXPORTER[export_format].new(params).export
    end
  end

  private
  
  def evaluate_object item_list,cust_field,key = :name,has_del_field = false
      item_list.delete_if do |item|
            item.symbolize_keys! unless item.is_a? HashWithIndifferentAccess
            field_type = item[:field_type] || item[:fieldtype]
            has_del_field = ALLOWED_CUSTOM_FIELDS.include?(field_type.to_sym) and item[key].to_s.eql?(cust_field.to_s)          
      end
    has_del_field
  end

  def evaluate_table_group_by cust_field,key = :name,has_del_field = false
    t_grp_by = self.attributes_list[:group_by]
    if t_grp_by.present?
       t_grp_by.symbolize_keys! unless t_grp_by.is_a? HashWithIndifferentAccess
      if ALLOWED_CUSTOM_FIELDS.include?(t_grp_by[:field_type].to_sym) and t_grp_by[key].to_s.eql?(cust_field.to_s)
        has_del_field = true
        self.attributes_list[:group_by] = {}
      end
    end
    has_del_field
  end

  def evaluate_chart_metrics cust_field,has_del_field=false
    chart_hash = extract_chart_metrics
    chart_hash[:to_check].each {|metric,field_name| has_del_field = true if field_name.eql?(cust_field)}
    self.chart_metrics = alter_chart_metrics(chart_hash[:chart_type]) if has_del_field   
    has_del_field
  end

  def alter_chart_metrics chart_type,result_set = []
    chart_id = CHART_TYPE_SYM_BY_ID[chart_type]
    extracts = Itil::CustomReports::ConstantFactory.get_default_chart_metrics(module_name)
    result_set << {:chart_type => CHART_TYPE_SYM_BY_ID[chart_type]}
    grp_clause  = {:field_type=>2, :field_name=> extracts[:group_by]}
    aggr_clause = {:field_type=>1, :field_name=> extracts[:aggr_on], :aggregate=> extracts[:aggr_func]}

    case chart_type
      when :vertical_bar,:pie_chart
        result_set += [{:x_axis => grp_clause}, {:y_axis => aggr_clause}]
      when :horizontal_bar
        result_set += [{:x_axis => aggr_clause}, {:y_axis => grp_clause }]
      when :line_chart
        result_set += [{:x_axis => {:field_type=>4, :field_name=>extracts[:time_line]}}, {:y_axis => aggr_clause}, {:z_axis => grp_clause }]
    end
    result_set
  end


  def extract_chart_metrics chart_hash = {},to_check ={}
    chart_metrics.each do |item|
      item.each do |key,value|
        if (key.to_sym).eql?(:chart_type)
          chart_hash[:chart_type] = CHART_TYPE_SYM_BY_ID.key(value)
        else
             field_type = FIELD_TYPE.key(value[:field_type]) || FIELD_TYPE.key(value["field_type"]) 
             case field_type
                  when :aggregate
                          chart_hash[:aggr_func] = value[:aggregate]
                          to_check[:aggr_on] = value[:field_name]
                    when :group_by 
                          to_check[:group_by] = value[:field_name]
                    when :metric 
                      #TODO:- To add metrics later
                    when :time_line   
                          to_check[:time_line] = value[:field_name]  
             end
        end
      end
    end
    chart_hash[:to_check] = to_check
    chart_hash
  end

  #START of CMDB Specific method
  def evaluate_cmdb_report args,bool_result = false #CI Type delete specific method
      ci_filter = filter_hash.find{|i| i[:fieldtype].eql?("default_ci_type") && i[:name].eql?("ci_type_id")}
      if ci_filter && ci_filter[:value].to_i == args[:ci_type_id] #Deleted CI Type being in mail filter
        bool_result = true
      else # Deleted CI Type being in sub filter, chart metrics, attributes list 
        result1 = evaluate_object(filter_hash,args[:ci_type_id],:ci_type_id)
        result2 = evaluate_table_group_by(args[:ci_type_id],:ci_type_id)
        result3 = evaluate_object(attributes_list[:attr_list],args[:ci_type_id],:ci_type_id)
        result4 = evaluate_cmdb_chart_metrics("_#{args[:ci_type_id]}") 
        bool_result = result1 || result2 || result3 || result4
      end
      reset_cmdb_report if bool_result
      bool_result
  end

   def evaluate_cmdb_chart_metrics cust_field,has_del_field=false
    chart_hash = extract_chart_metrics
    chart_hash[:to_check].each {|metric,field_name| has_del_field = true if (field_name =~ /#{cust_field}/) }
    self.chart_metrics = alter_chart_metrics(:vertical_bar) if has_del_field   
    has_del_field
  end

  def reset_cmdb_report
    report_hash = Itil::CustomReports::Constants::CmdbConstants::DEFAULT_REPORT_HASH
    self.filter_hash = report_hash[:filter_hash]
    self.chart_metrics =  alter_chart_metrics(:vertical_bar)
    self.attributes_list = report_hash[:attributes_list]
  end
  #END of CMDB Specific method

end
