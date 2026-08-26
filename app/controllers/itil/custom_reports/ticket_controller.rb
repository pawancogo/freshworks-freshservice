class Itil::CustomReports::TicketController < Itil::CustomReportsController 

  before_action { |c| c.requires_feature MODULE_VS_FEATURE["ticket"] }

  include Itil::CustomReports::Constants::TicketConstants
  include Itil::CustomReports::Ticket::ServiceRequestItemMethods

  def current_module
    @current_module = MODULE_NAME_BY_KEY[1]
  end

  def get_prefetch_filter
    selected_filters = params[:id].present? && @c_report.present? ? @c_report.filter_hash : PREFETCH_FILTER
    if params[:ticket_type_filter].present?
      selected_ticket_type = decode_and_symbolize(params[:ticket_type_filter]) 
      if params[:id].blank?  #New case
        selected_filters +=  selected_ticket_type
      else #Edit Case
        tkt_type_filter  = selected_filters.find {|i| i[:fieldtype].eql?("def_ticket_type")}
        tkt_type_filter ||= DEFAULT_TICKET_TYPE_FILTER 
        selected_filters = PREFETCH_FILTER + selected_ticket_type if tkt_type_filter[:value] != selected_ticket_type.first[:value]
      end
    end
    selected_filters
  end

  def fetch_option_list
    list= [["-1", I18n.t('none')]]
    case params[:field_type].to_sym
      when :def_department
        list += get_department_list
      when :default_req_location_id
        list += get_location_list
    end
    render :json => list.to_json
  end

  def get_mandatory_fields
    [{:name => "display_id", :label => I18n.t('custom_reports.ticket.field.display_id'),    :field_type => "rs_display_id"}]
  end
  
  def fetch_service_item_filters 
    render :json => (default_item_filters + custom_item_filters(params[:item_id])) || []
  end
  
  def fetch_ticket_type_properties
    respond_to do |format|
      format.js {
        @properties_obj = Itil::CustomReports::ConstantFactory.get_properties_class(:ticket).new()
        @properties_obj.fetch_properties({:ticket_type_id => params[:ticket_type_id].to_i})
        render :partial => 'itil/custom_reports/ticket/set_ticket_type_properties.rjs'
      }
    end
  end

  def fetch_service_item_report_properties
    respond_to do |format|
      format.js {
        @properties_obj = Itil::CustomReports::ConstantFactory.get_properties_class(:ticket).new()
        @properties_obj.fetch_service_item_report_metrics({:item_id => params[:value],:other_properties => true,:operator => params[:operator]})
        render :partial => 'itil/custom_reports/ticket/set_service_item_properties.rjs'
      }
    end
  end   
  
end