module Itil::CustomReportsHelper
  include Itil::CustomReports::DateConverter

  MODULES_FOR_PRIVILEGE_CHECK = ["cmdb", "ticket"]

  def generate_report_path(action=nil, c_report=nil)
    @current_module = c_report.module_name unless c_report.nil?
    unless @current_module.nil? 
      if action == nil || action == "create"
        send("itil_custom_reports_#{@current_module}_path", c_report)
      elsif action == "index"
        send("itil_custom_reports_#{@current_module}_index_path", c_report)
      elsif ["prefetch_report", "fetch_option_list", "fetch_cmdb_ci_type_property_set","fetch_ticket_type_properties","fetch_service_item_filters","fetch_service_item_report_properties"].include?(action)
        send("#{action}_itil_custom_reports_#{@current_module}_index_path", c_report)
      else
        c_report ? send("#{action}_itil_custom_reports_#{@current_module}_path", c_report) : send("#{action}_itil_custom_reports_#{@current_module}_path")
      end
    end
  end

  def privilege_key(privilege, mod=nil)
    @current_module = mod unless mod.nil?
    @current_module.eql?("contract") ? :"#{privilege}_cmdb_custom_reports" : :"#{privilege}_#{REPORT_MODULE_VS_NAMESPACE[@current_module]}_custom_reports"
  end

  def current_user_allowed?(privilege)
    privileged = current_user.privilege?(privilege_key(privilege))
    if MODULES_FOR_PRIVILEGE_CHECK.include?(@current_module) && !current_user.privilege?(:admin_tasks)
      privileged = privileged && current_user.owns_object?(@c_report)
    end
    privileged
  end

  def reorder_selected_fields_for_table (selected_fields = [],index = 1)
   sr_item_fields = [:service_item,:cost,:item_quantity,:estimated_delivery,:service_category,:item_stage]
   sr_item_fields.freeze
   ordered_fields = []
   @service_request_display = false
   selected_fields.delete_if do |field|
     flag = false
     if sr_item_fields.include?(field[:name].to_sym) || field.key?(:sr_item_id)
        ordered_fields << field
        if field[:field_type].eql?("nested_field")
          field[:nested_fields].each do |nf|
            ordered_fields << nf.merge({"sr_item_id" => field[:sr_item_id]})
          end
        end
       flag = true
     end
     flag
   end
   @service_request_display = true if ordered_fields.present?
   selected_fields.insert(index,ordered_fields).flatten!
  end

end