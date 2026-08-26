#vel -  change URL pattern as itil/customreports/#{module}/(new/edit/delete) - DONE
class Itil::CustomReportsController < ApplicationController
  require 'csv'
  include Itil::CustomReports::Constants::ReportConstants
  include Itil::CustomReports::ReportsHelper
  include Itil::CustomReports::PropertiesHelper
  include HelpdeskReports::Helper::ItilScheduledReports
  include HelpdeskReports::Helper::ItilPlanConstraints
  include Reports::FeatureCheck

  around_replica_for(actions: %i[show index])
  before_action :log_and_store_cname_params, only: [:create]
  before_action :verify_manage_report, only: [:new, :edit]

  before_action :set_selected_tab, only: [:new, :edit, :show]

  before_action :build_object, only: [:new, :create]
  before_action :load_object, only: [:edit, :destroy, :update_and_run_report, :show,
                                        :fetch_report_component, :paginate_report,
                                        :prefetch_report, :save_as_dialog, :send_report_email,
                                        :export_pdf, :export_csv, :export_xls,
                                        :get_send_export_email_form, :schedule]
  before_action :parse_and_set_params, only: [:create, :update_and_run_report]
  before_action :load_filters, only: [:new]
  before_action :load_edit_filter, only: [:edit]
  before_action :load_schedule_params, only: [:show]
  before_action :load_export_formats, only: [:show, :get_send_export_email_form]

  # before_action :throttle_export, :only => [:export_csv, :export_pdf, :send_report_email]

  skip_before_action :check_privilege, :verify_authenticity_token, only: [:download_file]

  EXPORT_FORMATS = ['pdf', 'xls', 'csv'].freeze

  def index
  	@custom_reports = scoper
  end

  def new
    #vel -  lets declare a constant for  "itil/custom_reports" and use across
   render(:template => 'itil/custom_reports/new')
  end

  def create
    #vel  -  this assignment can be done in parse_and_set_params method itself right?-> to be taken later
    @c_report.filter_hash = @filter_list
    @c_report.attributes_list = @field_list
    @c_report.chart_metrics = @chart_list
    @c_report.user_id = current_user.id

    if @c_report.save
      flash[:notice] = t(:'flash.general.create.success', :human_name => "Report")
      redirect_to "/itil/custom_reports/#{current_module}/#{@c_report.id}"
    else
      handle_failure
      render(:template => "itil/custom_reports/new")
    end
  end

  def handle_failure args={}
    load_filters(args)
      @filter_list.each do |filter|
        if filter[:operator].eql?("date_range")
          date_arr = filter[:value].split(" - ")
          filter[:value] = "#{(Time.zone.parse(date_arr[0]) + Time.zone.utc_offset).strftime('%d %b %Y')} - #{(Time.zone.parse(date_arr[1]) + Time.zone.utc_offset).strftime('%d %b %Y')} "
        end
      end
    convert_filter_date(:to_display)
    @date_data = [@filter_list.find{|i| i[:fieldtype] == "default_report_date"}]
    @edit_filter_data =  @filter_list - @date_data

  end

  def edit
    render(:template => "itil/custom_reports/edit")
  end

  def update_and_run_report
    #vel- we don't need the below variable assignment, since the params[:c_report] object itself symbolized 
    params[:c_report][:filter_hash] = @filter_list
    params[:c_report][:attributes_list] = @field_list
    params[:c_report][:chart_metrics] = @chart_list
    params[:report_action] =  "update" if params[:report_action].nil?
    
    case params[:report_action].to_sym 
        when :update
              @c_report.modified = false if @c_report.modified
              if @c_report.update(params[:c_report])
                  flash[:notice] = t(:'flash.general.update.success', :human_name => "Report")
                  redirect_to "/itil/custom_reports/#{current_module}/#{@c_report.id}"
              else
                  handle_failure
                  render(:template => 'itil/custom_reports/edit')
              end
        when :save_as_new
              report_obj =  Itil::CustomReport.new(params[:c_report])
              report_obj.name = params[:clone_report_name]
              report_obj.user_id = User.current.id
              if report_obj.save
                 flash[:notice] = t(:'flash.general.create.success', :human_name => "Report")
                 redirect_to "/itil/custom_reports/#{current_module}/#{report_obj.id}"
              else
                handle_failure
                render(:template => 'itil/custom_reports/edit')
              end
    end
  end

  def current_module
    #vel why we return CMDB by default ? it should be from which tab ..either CMDB or Change - DONE 
    @current_module ||= (params[:module_type] || @c_report.module_name)
  end

  def load_filters args={}
    @properties_obj =  Itil::CustomReports::ConstantFactory.get_properties_class(current_module).new()
    @properties_obj.fetch_properties(args)
  end

  def show
    flash[:error] = I18n.t('custom_reports.flash.property_issue') if @c_report.modified
    @transformed_filter = get_transformed_filter 
    render(:template => 'itil/custom_reports/show')   
  end

  def fetch_report_component
    respond_to do |format|
      format.js {
        if @c_report #to handle delete race condition
          if params[:component] == "table"
            if @c_report.attributes_list.count > 1
               #vel -  this paginate hash can be a CONSTANT ? - DONE
                result_set = get_count_and_table_data(REPORT_PAGINATE_DATA,@c_report.filter_hash,@c_report.attributes_list[:attr_list],@c_report.attributes_list[:group_by])
                if result_set.present?
                    @total_entries = result_set["count"] 
                    table_result = result_set["table_data"]
                    @readable_records = table_result.paginate(:per_page => ITEMS_PER_PAGE,:page => 1,:total_entries => @total_entries) if table_result.present?
                end
            end
            render :partial => "itil/custom_reports/table_component", :formats => [:rjs]
          elsif params[:component] == "chart"
            result_set = get_chart_data
            @graph_data_hash = result_set[:graph]
            @title = result_set[:title]
            render :partial => 'itil/custom_reports/chart_component', :formats => [:rjs]
          end
        else 
          render :partial => "itil/custom_reports/table_component", :formats => [:rjs]
        end
      }
    end
  end

  def prefetch_report
    @current_module     = Itil::CustomReport.get_module_name_by_key[params[:module_id].to_i]
    selected_filters    = get_prefetch_filter
    mandatory_field     = get_mandatory_fields
    selected_t_group_by = params[:table_group_by].present? ? ActiveSupport::JSON.decode(params[:table_group_by]) : {}
    selected_fields     = mandatory_field + ActiveSupport::JSON.decode(params[:field_list])
    @readable_records   = get_table_data(PREFETCH_PAGINATE_DATA,selected_filters,selected_fields,selected_t_group_by) if selected_fields.count > 1 
    render :partial => "itil/custom_reports/prefetch_data_table", :locals => {:selected_fields  => (mandatory_field + ActiveSupport::JSON.decode(params[:field_list])).map!(&:symbolize_keys!),
                                                                  :table_group_by   =>  selected_t_group_by.symbolize_keys!,
                                                                  :module_type      =>  current_module,
                                                                  :pre_selects      => mandatory_field}                                                        
  end

  def paginate_report 
    current_page = params[:page].to_i
    @total_entries = params[:total_entries]
    paginate_data = {:fetch_size => ITEMS_PER_PAGE, :offset => ITEMS_PER_PAGE * (current_page - 1) }
    result_set = get_table_data(paginate_data,@c_report.filter_hash,@c_report.attributes_list[:attr_list],@c_report.attributes_list[:group_by])
    dummy_elements = [*1..(ITEMS_PER_PAGE*(current_page - 1))]
    result_set.each {|r| dummy_elements << r }
    @readable_records = dummy_elements.paginate(:per_page => ITEMS_PER_PAGE,:page => current_page,
            :total_entries => @total_entries)
    render :partial => "itil/custom_reports/report_data_table" 
  end

  def destroy
      if @c_report.destroy
        respond_to do |format|
          format.json { render :json => {:status => true}.to_json }
          format.html { redirect_to("#{itil_reports_path}?module_type=#{@c_report.module_name}" , :notice => @c_report.name + ' was successfully deleted') }
        end
      else
        respond_to do |format|
          format.json { render :json => {:status => false}.to_json }
          format.html { redirect_to(generate_report_path(nil, @c_report), :notice => 'Oops! Could not be deleted') }
        end
      end
  end

  def send_report_email
    params.merge!(params[:itil_reports_export_email])
    params[:destination_type] = "others"
    enqueue_export_job(params[:format], "export_data.itil_custom_report_export.email_to_others_flash")
  end

  def export_to_self
    # expects params[:action] -> 'export_format' -> format should be in EXPORT_FORMATS
    params[:format] = params[:action].to_s.split('_').last
    params[:destination_type] = "self"
    enqueue_export_job(params[:format], "export_data.itil_custom_report_export.email_to_self_flash")
  end

# please leave this; can be used for debugging css/js issues
  # def export_pdf
  #   load_object
  #   params[:format] = "pdf"
  #   @report_title = "Itil #{@c_report.module_name.capitalize} Custom Report"
  #   # table
  #   @no_export_data = false
  #   query_params = {
  #     :account_id       => 1,
  #     :module_type      => @c_report.module_name,
  #     :selected_filters => @c_report.filter_hash,
  #     :selected_fields  => @c_report.attributes_list,
  #     :chart_metrics    => @c_report.chart_metrics
  #   }
  #   @is_pdf = true
  #   @table_result = get_table_data({},@c_report.filter_hash,@c_report.attributes_list[:attr_list],@c_report.attributes_list[:group_by])
  #   @transformed_filter = get_transformed_filter
  #   # graph
  #   @graph_data_hash = get_chart_data
  #   @title = @graph_data_hash[:title]
  #   @graph_data_hash = @graph_data_hash[:graph]
  #   @graph_data_hash[:is_pdf] = true
  #   @graph_data_hash[:default_trend] = 'by_quarter' # by_date, by_week, by_month, by_quarter
  #   page_props = get_page_props(@c_report.attributes_list[:attr_list].size)
  #   render({
  #     :pdf => @report_title,
  #     :layout => 'report/itil_custom_report_pdf.html',
  #     :show_as_html => true,
  #     :template => 'sections/generate_report_pdf.pdf.erb'}.merge(page_props.merge!(javascript_delay: 2000))
  #   )
  # end

  # def get_page_props(table_colums_size)
  #   case table_colums_size
  #   when 1..10
  #     {:page_size => "A3"}
  #   when 10..20
  #     {:page_size => "A0"}
  #   else
  #     {
  #       :page_width => 1189 * 2,
  #       :page_height => 841
  #     }
  #   end
  # end

  def save_as_dialog
    current_module
    render :partial => "itil/custom_reports/save_as_form"
  end
  
  def get_send_export_email_form
    render :partial => "itil/custom_reports/send_export_email_dialog"
  end
  
  def load_schedule_params
    @current_schedule = @c_report.scheduled_tasks.owned_by(current_user).first
    @current_schedule_params = @current_schedule.scheduled_export_params if @current_schedule
    @schedule_limit_exceeded = max_limits_by_account?(:itil_scheduled_report, current_module)
    @enable_schedule_report = enable_schedule_report?
  end

  def schedule
    @schedule = params[:schedule_config].deep_symbolize_keys
    @data_map ||= {}
    if @schedule.present?
      if @schedule[:enabled] == "true"
        @data_map[:schedule_config] = {enabled: true}
        @schedule[:schedule_configuration][:config][:custom_report_module] = current_module
        result = save_scheduled_report(@c_report)
        status = result.delete(:status)
      else 
        delete_scheduled_report(@c_report)
      end
    end
    render :json => result.to_json, status: status
  end

  def validate_report_name
    #vel -  validation for Report Name should include Module also, i,e two different module can have a report with same name - DONE
    #vel -  Add name also in the where clause & sql encode it before sending to db - DONE
    sanitized_report_name = ActionController::Base.helpers.sanitize(RailsSanitizer.full_sanitizer.sanitize(params["report_name"]))
    name = current_account.custom_reports.where(module_type: params[:module_type],name: sanitized_report_name).first 
    value = name.present? ? false : true
    render :json => value.to_json
  end

  def download_file
    path = "data/helpdesk/itil_report_export/#{params[:format]}/#{Rails.env}/#{Account.current.domain}/#{params[:date]}/#{params[:random_hash]}/#{params[:file_name]}.#{params[:format]}"
    redir_url = CloudAdapter::Storage.url_for(path, S3_CONFIG[:bucket], expires_in: 300, secure: true)
    redirect_to redir_url
  end

  private

  def set_selected_tab
    @selected_tab = :standard_reports
  end

  def scoper
    current_account.custom_reports
  end

  def build_object
     @c_report = params[:c_report].nil? ? Itil::CustomReport.new : scoper.build(params[:c_report])
  end

  def load_object
    @c_report = scoper.find_by(id: params[:id].to_i) if params[:id].present?
  end

  def verify_manage_report
    redirect_to root_path unless current_account.manage_custom_report?
  end

  # TODO: LegacyReport: Cleanup
  def enqueue_export_job(format, flash_msg)
    params[:format] = EXPORT_FORMATS.first unless EXPORT_FORMATS.include?(params[:format])
    params[:export_type] = "itil_custom_reports"
    params.merge!(JSON.parse(params[:data_hash]))
    # Resque.enqueue(HelpdeskReports::Workers::ItilExport, params)
    render json: { msg: t(flash_msg) % {:report_name => CGI.unescapeHTML(@c_report.name)} }
  end
  # TODO: LegacyReport: Cleanup

  def parse_and_set_params
    #vel- make the call to decode_and_symbolize method only once & symbolize all the keys in single short.-> to be taken later
    #vel- do we need all these variable ? , use the params[:c_report] object as pass by reference.-> to be taken later
    @current_module =  Itil::CustomReport.get_module_name_by_key[params[:c_report][:module_type].to_i]
    mandatory_field =  get_mandatory_fields
    date_filter = decode_and_symbolize(params[:date_data])
    date_filter.first[:fieldtype] = "default_report_date" if  date_filter.present?
    @filter_list = date_filter 
    if current_module.eql?("cmdb") && params[:ci_data]
      ci_filter = decode_and_symbolize(params[:ci_data]) 
      @filter_list += ci_filter
    elsif current_module.eql?("ticket") && params[:ticket_type_data]
      ticket_type_filter = decode_and_symbolize(params[:ticket_type_data]) 
      @filter_list += ticket_type_filter
    end
    @filter_list += decode_and_symbolize(params[:filter_data])
    convert_filter_date(:to_utc)
    attr_list = mandatory_field + decode_and_symbolize(params[:fields])
    group_by_list = params[:table_group_by].present? ? ActiveSupport::JSON.decode(params[:table_group_by]).symbolize_keys! : {}
    attr_list << group_by_list.clone if group_by_list.present? && !attr_list.find{|i| i[:name] == group_by_list[:name]}.present?
    @field_list = {:group_by => group_by_list, :attr_list => attr_list}
    @chart_list = decode_and_symbolize(params["c_report"]["chart_metrics"])
    @filter_list = @c_report.sanitize_array_values @filter_list
    @field_list = @c_report.sanitize_hash_values @field_list
    @chart_list = @c_report.sanitize_array_values @chart_list
  end

  def decode_subconditions(subcondt_filter)
    subcondt_filter[:subconditions].each do |key,value|
      subcondt_filter[:subconditions].delete(key) && next if value.blank?
        sub_filters = ActiveSupport::JSON.decode(value)
        sub_filters.each do |sc|
          sc.symbolize_keys!
          sc[:nested_rules] = (ActiveSupport::JSON.decode sc[:nested_rules]).map{ |i| i.symbolize_keys! } if sc[:nested_rules]
        end
      subcondt_filter[:subconditions][key] = sub_filters
    end
    subcondt_filter.delete(:subconditions) if subcondt_filter[:subconditions].blank?
  end

  def convert_filter_date conversion_type
    operator_set = [:date_range,:greater_date,:lesser_date,:on_date]
    @filter_list.each do |filter|
      convert_subcondition_filter_date(conversion_type,filter) if filter.key?(:subconditions)
      if operator_set.include?(filter[:operator].to_sym)
        if conversion_type.eql?(:to_utc)
            filter[:value] = fetch_range(filter)
        elsif conversion_type.eql?(:to_display)
            filter[:value] = edit_date_display(filter)
        end
      end
    end
  end

  def convert_subcondition_filter_date conversion_type,main_filter
    return if main_filter[:subconditions].blank?
    operator_set = [:date_range,:greater_date,:lesser_date,:on_date]
    main_filter[:subconditions].each do | obj_id, sub_filters |
      if sub_filters
        sub_filters.each do | subfilter |
          if operator_set.include?(subfilter[:operator].to_sym)
            if conversion_type.eql?(:to_utc)
                subfilter[:value] = fetch_range(subfilter)
            elsif conversion_type.eql?(:to_display)
                subfilter[:value] = edit_date_display(subfilter)
            end
          end
        end
      end
    end
  end

  def decode_and_symbolize item_list
      return [] if !item_list.present? 
      item_list = ActiveSupport::JSON.decode item_list
      item_list.each do |item|
        item.symbolize_keys!
        decode_subconditions(item) if item[:subconditions].present? 
        item[:nested_rules] = (ActiveSupport::JSON.decode item[:nested_rules]).map{ |i| i.symbolize_keys! }   if item[:nested_rules]
        item[:nested_fields] = item[:nested_fields].map{ |i| i.symbolize_keys! }  if item[:nested_fields].present?  
        item.each { |key,value| value.symbolize_keys! if value.is_a? Hash } unless item[:fieldtype].eql?("sr_service_item")
      end
      item_list
  end

  def load_edit_filter args={}
    flash[:error] = I18n.t('custom_reports.flash.property_issue') if @c_report.modified
    @filter_list =  @c_report.filter_hash
    convert_filter_date(:to_display)
    @date_data = [@filter_list.find{|i| i[:fieldtype] == "default_report_date"}]
    @edit_filter_data  =  @filter_list - @date_data
    if current_module.eql?("cmdb")
      @ci_data = [@filter_list.find{|i| i[:fieldtype] == "default_ci_type"}]
      args[:ci_type_id] =   @ci_data.first[:value].to_i
      @edit_filter_data = @edit_filter_data - @ci_data
    elsif current_module.eql?("ticket")
      @filter_list.map { |t_filter|
        @ticket_type_data = [t_filter] if t_filter[:fieldtype] == "def_ticket_type"
        @ticket_type_data ||= [DEFAULT_TICKET_TYPE_FILTER]
        args[:item_id],args[:operator] = t_filter[:value],t_filter[:operator] if t_filter[:fieldtype] == "sr_service_item"
      }
      args[:ticket_type_id] = @ticket_type_data.first[:value].to_i
      @edit_filter_data = @edit_filter_data - @ticket_type_data
      args[:other_properties] = false
      edit_subconditions_data(@edit_filter_data)
    end
    load_filters(args)
    automcomplete_set = [:rs_requester_id,:general_used_by,:default_installed_machine,:def_requester,:sr_requested_for]
    automcomplete_set.push(:general_department, :def_department) if department_search_enabled?
    @filter_list.each do |req_data|
        if automcomplete_set.include?(req_data[:fieldtype].to_sym)
          if req_data[:value].is_a?(Array) 
              if req_data[:fieldtype].eql?("default_installed_machine".freeze)   
                val = current_account.config_items.select("id, name").where(id: req_data[:value]).collect{|i| {:id => i.id,:text => i.name }} 
              elsif req_data[:fieldtype].eql?("general_department".freeze) || req_data[:fieldtype].eql?("def_department".freeze)
                val = Itil::Department.get_departments_by_ids(req_data[:value].join(',')).collect { |u| {:id => u[0], :text => u[1]}} unless req_data[:value].blank?
              else
                val = User.where(id: req_data[:value]).collect{|i| {:id => i.id,:text => i.name }} 
              end
              val << {:id=>"-1", :text=> I18n.t('none') } if req_data[:value].include?("-1") 
              req_data[:value] = val
          else
              if req_data[:value].eql?("-1") 
                val = I18n.t('none')
              elsif req_data[:fieldtype].eql?("default_installed_machine".freeze) 
                val = current_account.config_items.select("name").find_by(id: req_data[:value]).try(:name)
              elsif req_data[:fieldtype].eql?("general_department".freeze) || req_data[:fieldtype].eql?("def_department".freeze)
                val = current_account.departments.select("name").find_by(id: req_data[:value]).try(:name)
              else
                val = User.find_by(id: req_data[:value]).try(:name)
              end
              req_data[:value] = {:id => req_data[:value], :text => val}
          end
        end
    end
  end
  
  def get_prefetch_filter
    params[:id].present? && @c_report.present? ? @c_report.filter_hash : PREFETCH_FILTER
  end

  def load_export_formats
    @export_formats = EXPORT_FORMATS
  end

  def accessible_permit_keys
    [:name, :description, :module_type, :is_default, :path, :is_old_report,
      :filter_hash, :attributes_list, :chart_metrics]
  end

  def permit_cname
    :c_report
  end

  def log_and_store_cname_params
    Rails.logger.info("All params from custom_reports_controller #{action_name}: #{params['c_report']}")
    key = Redis::RedisKeys.key(:custom_reports_controller_params, action_name)
    BaseRedis.sadd(key, params[:c_report]&.keys)
  end

  # def set_export_id
  #   data_export = current_user.data_exports.new(
  #                               :source => DataExport::EXPORT_TYPE[:itil_custom_report],
  #                               :status => DataExport::EXPORT_STATUS[:started]
  #                             )
  #   data_export.save
  #   params[:data_export_id] = data_export.id
  # end
  # 
  # def rotate_export
  #   exports_by_current_user = current_user.data_exports.of_type("itil_custom_report")
  #   exports_by_current_user.first.destroy if exports_by_current_user.count >= DATA_EXPORTS_PER_USER
  # end
  # 
  # def new_export_allowed?(latest_export)
  #   !latest_export || (latest_export.status == DataExport::EXPORT_STATUS[:completed] || latest_export.updated_at < (Time.now - 30.minutes))
  # end
  # 
  # def throttle_export
  #   set_time_zone
  #   if new_export_allowed?(current_user.data_exports.of_type("itil_custom_report").last)
  #     set_export_id
  #     rotate_export
  #   else
  #     flash_msg = "Max export limit exceeded!.. Please wait.."
  #     render json: { msg: flash_msg }, status: :unprocessable_entity
  #   end
  # end

  EXPORT_FORMATS.each do |format|
    alias_method :"export_#{format}", :export_to_self
  end
end
