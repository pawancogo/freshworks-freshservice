class Itil::CustomReports::Change::ChangeReportProperties < Itil::CustomReports::ReportProperties
  
  include Itil::CustomReports::Change::ChangeChartMetrics

  DEFAULT_DATES = [ [ :created_at ,"custom_reports.changes.created_at", :rs_created_at]]
           
  ADDITIONAL_DATES = [
    [ :planned_start_date, "custom_reports.changes.planned_start_date", :rs_planned_start_date  ],
    [ :planned_end_date,   "custom_reports.changes.planned_end_date",   :rs_planned_end_date    ],
    [ :assigned_at ,       "custom_reports.changes.assigned_at",        :rs_assigned_at         ],
    [ :closed_at   ,       "custom_reports.changes.closed_at",          :rs_closed_at           ]
  ] 


  REDSHIFT_FIELDS = [
    [ :release_id , "custom_reports.changes.release_id", :rs_release_id],
    [ :approval_status , "custom_reports.changes.approval_status", :rs_approval_status],
    [ :created_at , "custom_reports.changes.created_at", :rs_created_at],
    [ :assigned_at , "custom_reports.changes.assigned_at", :rs_assigned_at],
    [ :closed_at , "custom_reports.changes.closed_at", :rs_closed_at],
    [ :time_to_close_in_chrs , "custom_reports.changes.time_to_close_in_chrs", :rs_closed_at_in_chrs],
    [ :associated_problems_count , "custom_reports.changes.associated_problems_count", :rs_problem_count],
    [ :associated_incidents_initiating_count, "custom_reports.changes.associated_incidents_initiating_count", :rs_incident_initiating_count],
    [ :associated_incidents_caused_due_to_count, "custom_reports.changes.associated_incidents_caused_due_to_count", :rs_incident_due_to_count],
    [ :associated_ci_count , "custom_reports.changes.associated_ci_count", :rs_ci_count]

  ]


  def initialize
    super({:module_type => "change"})
    rejected_field_types = [:default_department]
    @custom_fields.to_a.delete_if{|i| rejected_field_types.include?(i.field_type.to_sym)}
  end

  def change_filters  
    [
        { :name => -2, :value => I18n.t('click_to_select_filter') },
        { :name => "status", :value => I18n.t("custom_reports.changes.status"), :domtype => "custom_select",
          :choices => get_status_from_cache , :operatortype => "multi_select", :fieldtype => "rs_status" },
        { :name => "priority", :value => I18n.t("custom_reports.changes.priority"), :domtype => "custom_select", 
          :choices => Itil::ChangeConstants.priorities_list_name, :operatortype => "multi_select" , :fieldtype => "rs_priority" },
        { :name => 'impact', :value => I18n.t("custom_reports.changes.impact"), :domtype => 'custom_select', 
          :choices => Itil::ChangeConstants.impact_list_name,:operatortype => "multi_select", :fieldtype => "rs_impact" }, 
        { :name => 'risk', :value => I18n.t("custom_reports.changes.risk"), :domtype => 'custom_select', 
          :choices =>Itil::ChangeConstants.risk_list_name, :operatortype => "multi_select" , :fieldtype => "rs_risk" },
        { :name => 'change_type', :value => I18n.t("custom_reports.changes.change_type"), :domtype => 'custom_select', 
          :choices => Itil::ChangeTypeUtils.change_types_for_filter,:operatortype => "multi_select", :fieldtype => "rs_change_type" },
        { :name => 'approval_status', :value => I18n.t("custom_reports.changes.approval_status") , :domtype => 'custom_select', 
          :choices => Itil::ChangeConstants.approval_status_list_name,:operatortype => "multi_select", :fieldtype => "rs_approval_status" },  
        { :name => "owner_id", :value => I18n.t("custom_reports.changes.agent"), :domtype => "custom_select",
          :operatortype => "multi_select", :choices => get_agents_from_cache , :fieldtype => "rs_owner_id" },
        { :name => "group_id", :value =>   I18n.t("custom_reports.changes.group") , :domtype => "custom_select",
          :operatortype => "multi_select", :choices => get_groups_from_cache , :fieldtype => "rs_group_id" },
        { :name => "requester_id", :value => I18n.t("custom_reports.changes.#{i18n_key_transform('requester')}"), :domtype => "autocomplete_dropdown",
          :operatortype => "multi_select", :choices => nil , :fieldtype => "rs_requester_id" ,:url => "/search/autocomplete/requesters"}
    ]
  end

  def fetch_group_by_list
    @group_by_list = get_group_by_list + custom_fields.map{|i| {:name => i.name,:label => i.label, :field_type => i.field_type} if [:custom_checkbox,:custom_dropdown,:custom_date].include?(i.field_type.to_sym) }.compact
  end

end