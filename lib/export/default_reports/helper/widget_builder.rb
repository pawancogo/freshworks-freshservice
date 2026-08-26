# frozen_string_literal: true

class Export::DefaultReports::Helper::WidgetBuilder
  # insert selected metrics to the report and configure the layout accordingly
  def self.reconstruct_widgets_and_layout(view, reports_meta, tkt_attribute_obj)
    if Export::DefaultReports::Constants::Common::ANALYSIS_REPORTS.include? view.report_type
      case view.report_type
      when Export::DefaultReports::Constants::Common::REPORT_TYPE_BY_KEY[:agent_analysis]
        meta = { attribute: 'agent_id', resource_table: 'helpdesk_user', resource_label: 'Users' , include_empty: false , include_sort: true }
        chart_type = 'horizontal_bar'
      when Export::DefaultReports::Constants::Common::REPORT_TYPE_BY_KEY[:group_analysis]
        meta = { attribute: 'group_id', resource_table: 'helpdesk_group', resource_label: 'Groups', include_empty: false, include_sort: true }
        chart_type = 'horizontal_bar'
      when Export::DefaultReports::Constants::Common::REPORT_TYPE_BY_KEY[:department_analysis]
        meta = { attribute: 'department_id', resource_table: 'helpdesk_department', resource_label: 'Departments', include_empty: false, include_sort: true }
        chart_type = 'horizontal_bar'
      when Export::DefaultReports::Constants::Common::REPORT_TYPE_BY_KEY[:agent_comparison]
        meta = { attribute: 'agent_id', resource_table: 'helpdesk_user', resource_label: 'Users', include_empty: true, include_sort: false }
        chart_type = 'bar'
      when Export::DefaultReports::Constants::Common::REPORT_TYPE_BY_KEY[:group_comparison]
        meta = { attribute: 'group_id', resource_table: 'helpdesk_group', resource_label: 'Groups', include_empty: true, include_sort: false }
        chart_type = 'bar'
      else
        meta = { attribute: 'agent_id', resource_table: 'helpdesk_user', resource_label: 'Users' , include_empty: true , include_sort: false }
        chart_type = 'bar'
      end
      process_analysis_report(view, reports_meta, tkt_attribute_obj, meta, chart_type)
    elsif Export::DefaultReports::Constants::Common::GLANCE_REPORTS.include? view.report_type
      process_glance_report(view, reports_meta, tkt_attribute_obj)
    elsif Export::DefaultReports::Constants::Common::HD_LOAD_ANALYSIS_REPORT.include? view.report_type
      process_hd_load_analysis_report(view, reports_meta, tkt_attribute_obj)
    elsif Export::DefaultReports::Constants::Common::HD_PERF_ANALYSIS_REPORTS.include? view.report_type
      process_hd_per_analysis_widgets(view, reports_meta, tkt_attribute_obj)
    end
  end

  private

  def self.process_analysis_report(view, reports_meta, tkt_attribute_obj, meta, chart_type)
    begin
      selected_metrics = []
      distinct_widgets = []
      widgets = []
      acc_id = view.account_id

      selected_metrics << view.data_hash[:comparison_selected].split(',') if view.data_hash[:comparison_selected]
      selected_metrics << view.data_hash[:metric_selected].split(',') if view.data_hash[:metric_selected]
      selected_metrics.flatten!
      # rearrange the widgets in static order same as legacy reports
      selected_metrics = Export::DefaultReports::Constants::WidgetMappings::ANALYSIS_WIDGETS_ORDER[view.report_type.to_s.to_sym] & selected_metrics
      # insert selected metrics as widgets
      selected_metrics.each do |comparison|
        widgets << Export::DefaultReports::Constants::WidgetMappings::TOP_N_ANALYSIS_REPORT_WIDGETS_BY_KEY[comparison.to_sym].constantize.get_widget(acc_id, tkt_attribute_obj, meta, chart_type)
      end
      reports_meta[:reportsMeta][0][:widgets] = widgets
      Export::DefaultReports::Helper::LayoutBuilder.configure_layout(widgets, reports_meta, 3, 3, 4, distinct_widgets)
    rescue => e
      raise e, "Exception in WidgetBuilder.process_analysis_report, Failed to build widgets for Analysis report : #{e}", e.backtrace
    end
  end

  def self.process_glance_report(view, reports_meta, tkt_attribute_obj)
    begin
      distinct_widgets = []
      widgets = []
      acc_id = view.account_id
      Export::DefaultReports::Constants::WidgetMappings::GLANCE_REPORT_WIDGETS_BY_KEY.each do |_widget_name, val|
        widgets << val.constantize.get_widget(acc_id, tkt_attribute_obj)
      end
      Export::DefaultReports::Constants::WidgetMappings::GLANCE_REPORT_DISTINCT_WIDGETS_BY_KEY.each do |_widget_name, val|
        distinct_widgets << val.constantize.get_widget(acc_id, tkt_attribute_obj)
      end
      reports_meta[:reportsMeta][0][:widgets] = widgets + distinct_widgets
      Export::DefaultReports::Helper::LayoutBuilder.configure_layout(widgets, reports_meta, 2, 2, 6, distinct_widgets, 1)
    rescue => e
      raise e, "Exception in WidgetBuilder.process_glance_report, Failed to build widgets for at a glance report : #{e}", e.backtrace
    end
  end

  def self.process_hd_load_analysis_report(view, reports_meta, tkt_attribute_obj)
    begin
      widgets = []
      acc_id = view.account_id
      Export::DefaultReports::Constants::WidgetMappings::HD_LOAD_ANALYSIS_WIDGETS_BY_KEY.each do |_widget_name, val|
        widgets << val.constantize.get_widget(acc_id, tkt_attribute_obj)
      end
      reports_meta[:reportsMeta][0][:widgets] = widgets
      Export::DefaultReports::Helper::LayoutBuilder.configure_layout(widgets, reports_meta, 12, 4, 1, nil)
    rescue => e
      raise e, "Exception in WidgetBuilder.process_hd_load_analysis_report, Failed to build widgets for Helpdesk load Analysis report : #{e}", e.backtrace
    end
  end

  def self.process_hd_per_analysis_widgets(view, reports_meta, tkt_attribute_obj)
    begin
      widgets = []
      acc_id = view.account_id
      Export::DefaultReports::Constants::WidgetMappings::HD_PERF_ANALYSIS_WIDGETS_BY_KEY.each do |_widget_name, val|
        widgets << val.constantize.get_widget(acc_id, tkt_attribute_obj)
      end
      reports_meta[:reportsMeta][0][:widgets] = widgets
      Export::DefaultReports::Helper::LayoutBuilder.configure_layout(widgets, reports_meta, 12, 3, 1, nil)
    rescue => e
      raise e, "Exception in WidgetBuilder.process_hd_per_analysis_widgets, Failed to build widgets for Helpdesk performance Analysis report : #{e}", e.backtrace
    end
  end
end
