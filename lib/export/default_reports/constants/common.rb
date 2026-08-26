# frozen_string_literal: true

module Export::DefaultReports::Constants::Common
  MIGRATED_VIEW_NAME_PREFIX = 'Tickets Report: '
  TICKET_ATTRIBUTE_OBJECT_LOAD_RETRY = 3

  REPORT_TYPE = [
    # key, code, params
    [:helpdesk_glance, 101, { name: 'Helpdesk At a glance report', description: 'Get a quick overview of all the tickets that came in during the selected date range', page_layout: { title: 'Helpdesk at a Glance', width: 16, height: 9, } }],
    [:customer_glance, 102, nil],
    [:agent_glance, 103, { name: 'Agent at a Glance reports', description: 'Analyse the performance of a specific agent during the selected date range', page_layout: { title: 'Agent at a Glance', width: 16, height: 9, } }],
    [:group_glance, 104, { name: 'Group at a Glance reports', description: 'Analyse the performance of a specific group during the selected date range', page_layout: { title: 'Group at a Glance', width: 16, height: 9, } }],
    [:agent_analysis, 201, { name: 'Agent Top-N Analysis', description: 'View a list of your top performing agents or the ones that need improvement', page_layout: { title: 'Agent Top-N Analysis', width: 9, height: 9, } }],
    [:group_analysis, 202, { name: 'Group Top-N Analysis', description: 'View a list of your top performing groups or the ones that need improvement', page_layout: { title: 'Group Top-N Analysis', width: 9, height: 9, } }],
    [:customer_analysis, 203, { name: 'Customer Analysis report', description: 'Overview of your top customers', page_layout: { title: 'Customer Top-N Analysis', width: 9, height: 9, } }],
    [:helpdesk_peformance_analysis, 204, { name: 'Helpdesk Performance Analysis', description: 'Check how quickly and efficiently your agents resolve tickets', page_layout: { title: 'Helpdesk Performance Analysis', width: 16, height: 9, } }],
    [:helpdesk_load_analysis, 205, { name: 'Helpdesk Load Analysis Report', description: 'Analyse the workload on your agents and see how they fared at handling it', page_layout: { title: 'Helpdesk Load Analysis', width: 16, height: 9, } }],
    [:agent_comparison, 301, { name: 'Agent Comparison report', description: 'Compare agents on the basis of key metrics', page_layout: { title: 'Agent Comparison', width: 9, height: 9, } }],
    [:group_comparison, 302, { name: 'Group Comparison report', description: 'Compare groups on the basis of key metrics', page_layout: { title: 'Group Comparison', width: 9, height: 9, } }],
    [:department_glance, 303, { name: 'Department at a Glance', description: 'Analyse the performance of a specific department during the selected date range', page_layout: { title: 'At a Glance reports', width: 16, height: 9, } }],
    [:department_analysis, 304, { name: 'Department Top-N Analysis', description: 'View a list of your top performing departments or the ones that need improvement', page_layout: { title: 'Department Top-N Analysis', width: 9, height: 9, } }],
  ]
  REPORT_TYPE_BY_KEY = Hash[REPORT_TYPE.map { |i| [i[0], i[1]] }]
  REPORT_PARAMS_BY_TYPE = Hash[REPORT_TYPE.map { |i| [i[1], i[2]] }]

  ANALYSIS_REPORTS = [REPORT_TYPE_BY_KEY[:agent_analysis],
                      REPORT_TYPE_BY_KEY[:group_analysis],
                      REPORT_TYPE_BY_KEY[:customer_analysis],
                      REPORT_TYPE_BY_KEY[:department_analysis],
                      REPORT_TYPE_BY_KEY[:agent_comparison],
                      REPORT_TYPE_BY_KEY[:group_comparison]]

  GLANCE_REPORTS = [REPORT_TYPE_BY_KEY[:helpdesk_glance],
                    REPORT_TYPE_BY_KEY[:customer_glance],
                    REPORT_TYPE_BY_KEY[:agent_glance],
                    REPORT_TYPE_BY_KEY[:department_glance],
                    REPORT_TYPE_BY_KEY[:group_glance]]

  HD_LOAD_ANALYSIS_REPORT = [REPORT_TYPE_BY_KEY[:helpdesk_load_analysis]]
  HD_PERF_ANALYSIS_REPORTS = [REPORT_TYPE_BY_KEY[:helpdesk_peformance_analysis]]

  REPORT_TEMPLATES_BY_TYPE = {
    'Export::DefaultReports::Templates::HelpdeskAtAGlance': %w[glance agent_glance group_glance department_glance], # mapped to fake report id DR-[1-4]
    'Export::DefaultReports::Templates::LoadAnalysis': %w[default], # mapped to fake report id DR-5
    'Export::DefaultReports::Templates::PerformanceAnalysis': %w[default], # mapped to fake report id DR-6
    'Export::DefaultReports::Templates::Csat': %w[default], # mapped to fake report id DR-7
    'Export::DefaultReports::Templates::AgentTicketSummary': %w[default], # mapped to fake report id DR-8
    'Export::DefaultReports::Templates::GroupTicketSummary': %w[default], # mapped to fake report id DR-9
    'Export::DefaultReports::Templates::Comparison': %w[agent group], # mapped to fake report id DR-[10-11]
    'Export::DefaultReports::Templates::TimeSheet': %w[default], # mapped to fake report id DR-[12]
    'Export::DefaultReports::Templates::TopN': %w[agent group department] # mapped to fake report id DR-[13-15]
  }
end
