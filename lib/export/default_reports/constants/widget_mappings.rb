# frozen_string_literal: true

module Export::DefaultReports::Constants::WidgetMappings
  # top n analysis all widgets
  MODULE_ANALYSIS_REPORT_WIDGETS = 'Export::DefaultReports::Widgets::Analysis::'
  TOP_N_ANALYSIS_REPORT_WIDGETS_BY_KEY = {
    sla_tickets: "#{MODULE_ANALYSIS_REPORT_WIDGETS}SlaPercentage",
    SLA_tickets: "#{MODULE_ANALYSIS_REPORT_WIDGETS}SlaPercentage",
    SLA_DESC_tickets: "#{MODULE_ANALYSIS_REPORT_WIDGETS}SlaPercentage", # agent top n, group to n have this metric
    assigned_tickets: "#{MODULE_ANALYSIS_REPORT_WIDGETS}TicketsAssigned",
    fcr_tickets: "#{MODULE_ANALYSIS_REPORT_WIDGETS}FcrPercentage",
    FCR_tickets: "#{MODULE_ANALYSIS_REPORT_WIDGETS}FcrPercentage",
    avg_agent_interactions: "#{MODULE_ANALYSIS_REPORT_WIDGETS}AverageAgentInteractions",
    avg_first_response_time: "#{MODULE_ANALYSIS_REPORT_WIDGETS}AverageFirstResponseTime",
    resolved_tickets: "#{MODULE_ANALYSIS_REPORT_WIDGETS}TicketsResolved",
    avg_resolution_time: "#{MODULE_ANALYSIS_REPORT_WIDGETS}AverageResolutionTime",
    backlog_tickets: "#{MODULE_ANALYSIS_REPORT_WIDGETS}TicketsBacklog",
    num_of_reopens: "#{MODULE_ANALYSIS_REPORT_WIDGETS}NumberOfReopens",
    avg_response_time: "#{MODULE_ANALYSIS_REPORT_WIDGETS}AverageResponseTime",
    received_tickets: "#{MODULE_ANALYSIS_REPORT_WIDGETS}TicketsSubmitted",
    happy_customers: "#{MODULE_ANALYSIS_REPORT_WIDGETS}HappyCustomers",
    frustrated_customers: "#{MODULE_ANALYSIS_REPORT_WIDGETS}FrustratedCustomers",
    avg_customer_interactions: "#{MODULE_ANALYSIS_REPORT_WIDGETS}AvgCustomerInteractions",
  }

  # top n analysis report widget's static order
  ANALYSIS_WIDGETS_ORDER = {
    "201": %w[assigned_tickets resolved_tickets backlog_tickets num_of_reopens FCR_tickets SLA_DESC_tickets avg_agent_interactions avg_resolution_time avg_first_response_time avg_response_time happy_customers], # agent_analysis top n
    "202": %w[assigned_tickets resolved_tickets backlog_tickets num_of_reopens FCR_tickets SLA_DESC_tickets avg_agent_interactions avg_resolution_time avg_first_response_time avg_response_time happy_customers], # group_analysis top n
    "203": %w[received_tickets resolved_tickets backlog_tickets FCR_tickets SLA_tickets avg_resolution_time avg_first_response_time avg_response_time avg_customer_interactions happy_customers frustrated_customers], # customer_analysis top n
    "304": %w[received_tickets resolved_tickets backlog_tickets FCR_tickets SLA_tickets avg_resolution_time avg_first_response_time avg_response_time avg_customer_interactions happy_customers frustrated_customers], # department_analysis top n
    "301": %w[assigned_tickets resolved_tickets backlog_tickets num_of_reopens fcr_tickets sla_tickets avg_agent_interactions avg_resolution_time avg_first_response_time avg_response_time], # agent_comparison
    "302": %w[assigned_tickets resolved_tickets backlog_tickets num_of_reopens fcr_tickets sla_tickets avg_agent_interactions avg_resolution_time avg_first_response_time avg_response_time] # group_comparison
  }

  # glance report widgets
  MODULE_GLANCE_REPORT_WIDGETS = 'Export::DefaultReports::Widgets::Glance::'
  GLANCE_REPORT_WIDGETS_BY_KEY = {
    received_tickets: "#{MODULE_GLANCE_REPORT_WIDGETS}TicketsReceived",
    resolved_tickets: "#{MODULE_GLANCE_REPORT_WIDGETS}TicketsResolved",
    backlog_tickets: "#{MODULE_GLANCE_REPORT_WIDGETS}TicketsBacklog",
    avg_response_time: "#{MODULE_GLANCE_REPORT_WIDGETS}AverageResponseTime",
    avg_first_response_time: "#{MODULE_GLANCE_REPORT_WIDGETS}AverageFirstResponseTime",
    avg_resolution_time: "#{MODULE_GLANCE_REPORT_WIDGETS}AverageResolutionTime",
    avg_cust_interactions: "#{MODULE_GLANCE_REPORT_WIDGETS}AverageCustomerInteractions",
    avg_agent_interactions: "#{MODULE_GLANCE_REPORT_WIDGETS}AverageAgentInteractions",
    num_of_reopens: "#{MODULE_GLANCE_REPORT_WIDGETS}NumberOfReopens",
    no_of_reassigns: "#{MODULE_GLANCE_REPORT_WIDGETS}AgentReassigned",
    sla_tickets: "#{MODULE_GLANCE_REPORT_WIDGETS}SlaPercentage",
    fcr_tickets: "#{MODULE_GLANCE_REPORT_WIDGETS}FcrPercentage",
  }

  GLANCE_REPORT_DISTINCT_WIDGETS_BY_KEY = {
    ticket_by_source: "#{MODULE_GLANCE_REPORT_WIDGETS}TicketsBySource",
    tickets_by_type: "#{MODULE_GLANCE_REPORT_WIDGETS}TicketsByType",
    tickets_by_priority: "#{MODULE_GLANCE_REPORT_WIDGETS}TicketsByPriority"
  }

  # hd load analysis widgets
  MODULE_HD_LOAD_ANALYSIS_WIDGETS = 'Export::DefaultReports::Widgets::HdLoadAnalysis::'
  HD_LOAD_ANALYSIS_WIDGETS_BY_KEY = {
    tickets_by_status: "#{MODULE_HD_LOAD_ANALYSIS_WIDGETS}TicketsStatusComparison",
    tickets_by_source: "#{MODULE_HD_LOAD_ANALYSIS_WIDGETS}TicketsBySource",
    tickets_by_arrival_time: "#{MODULE_HD_LOAD_ANALYSIS_WIDGETS}TicketsByTimeOfArrival",
  }

  # hd performance analysis report widgets
  MODULE_HD_PERF_ANALYSIS_WIDGETS = 'Export::DefaultReports::Widgets::HdPerfAnalysis::'
  HD_PERF_ANALYSIS_WIDGETS_BY_KEY = {
    response_accuracy: "#{MODULE_HD_PERF_ANALYSIS_WIDGETS}ResponseAccuracy",
    response_time: "#{MODULE_HD_PERF_ANALYSIS_WIDGETS}ResponseTime",
    avg_cust_vs_agent_interactions: "#{MODULE_HD_PERF_ANALYSIS_WIDGETS}AvgCustVsAgentInteractions",
    tickets_assignment: "#{MODULE_HD_PERF_ANALYSIS_WIDGETS}TicketsAssignment",
  }
end
