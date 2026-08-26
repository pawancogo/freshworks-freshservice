module Itil::ItilModelExtension

  HEADING = "__heading__".freeze
  
  def self.common_csv_headers
    common_csv_headers = [
      {:label => I18n.t("problem_fields.fields.subject"), :value => "subject".freeze, alias: "ticket_subject".freeze, :selected => true},
      {:label => I18n.t("problem_fields.fields.description"), :value => "description".freeze, :selected => false},
      {:label => I18n.t("problem_fields.fields.agent_name"), :value => "owner".freeze, alias: "assigned_to".freeze, :selected => false},
      {:label => I18n.t("problem_fields.fields.group"), :value => "group_name".freeze, :selected => false},
      {:label => I18n.t("problem_fields.fields.created_time"), :value => "created_at".freeze, alias: "created_at_date".freeze, :selected => false},
      {:label => I18n.t("problem_fields.fields.last_updated_time"), :value => "updated_at".freeze, :selected => false},
      {:label => I18n.t("problem_fields.fields.department"), :value => "department_name".freeze, :selected => false}
    ]
    common_csv_headers << { label: I18n.t('change_fields.fields.workspace_id'), value: 'workspace_name'.freeze, selected: true } if Workspace.multi_workspace_mode?
    common_csv_headers
  end

  def self.change_v2_headers
    change_v2_headers = [
      { label: I18n.t('export_data.fields.requester_vip'), value: 'requester_vip', selected: false },
      { label: I18n.t('export_data.fields.requester_location'), value: 'requester_location_name', selected: false }
    ]
    change_v2_headers << { label: I18n.t("problem_fields.fields.due_by_time"), value: "due_by".freeze, alias: "due_date".freeze, selected: false } if Account.current.change_sla_policy_enabled?
    change_v2_headers
  end

  def self.problem_csv_headers
    results = ([
      {:label => I18n.t("problem_fields.fields.problem_id"), :value => "display_id".freeze, :selected => true},
      {:label => I18n.t("problem_fields.fields.requester"), :value => "requester_info".freeze, alias: "requester".freeze, :selected => true},
      {label: I18n.t("problem_fields.fields.status"), value: "status_name".freeze, alias: "status".freeze, selected: true},
      {label: I18n.t("problem_fields.fields.priority"), value: "priority_name".freeze, alias: "priority".freeze, selected: false},
      {:label => I18n.t("problem_fields.fields.impact"), :value => "impact_name".freeze, alias: "impact".freeze, :selected => false},
      {:label => I18n.t("problem_fields.fields.closed_time"), :value => "closed_at".freeze, :selected => false},
      {:label => I18n.t("problem_fields.fields.due_by_time"), :value => "due_by".freeze, alias: "due_date".freeze, :selected => false}
    ]).concat(common_csv_headers)
    if Account.current.workload_management_enabled?
      results << {label: I18n.t('export_data.fields.planned_start_date'), value: 'planned_start_date', selected: false}
      results << {label: I18n.t('export_data.fields.planned_end_date'), value: 'planned_end_date', selected: false}
      results << {label: I18n.t('export_data.fields.planned_effort'), value: 'planned_effort', selected: false}
    end
    results
  end

  def self.change_csv_headers
    results = ([
      {:label => I18n.t("change_fields.fields.change_id"), :value => "display_id".freeze, :selected => true},
      {:label => I18n.t("change_fields.fields.requester"), :value => "requester_info".freeze, :selected => true},
      {label: Itil::ChangeField.change_fields_custom_labels[:impact], value: "impact_name".freeze, alias: "impact".freeze, selected: false},
      {label: Itil::ChangeField.change_fields_custom_labels[:status], value: "status_name".freeze, alias: "status".freeze, selected: false},
      {label: Itil::ChangeField.change_fields_custom_labels[:priority], value: "priority_name".freeze, alias: "priority".freeze, selected: false},
      {label: Itil::ChangeField.change_fields_custom_labels[:risk], value: "risk_type".freeze, alias: "risk".freeze, selected: false},
      {label: Itil::ChangeField.change_fields_custom_labels[:planned_start_date], value: "planned_start_date".freeze, selected: false},
      {label: Itil::ChangeField.change_fields_custom_labels[:planned_end_date], value: "planned_end_date".freeze, selected: false},
      {:label => I18n.t("change_fields.fields.closed_time"), :value => "closed_at".freeze, :selected => false},
      {label: Itil::ChangeField.change_fields_custom_labels[:change_type], value: "change_type_name".freeze, alias: "change_type".freeze, selected: false},
      {label: I18n.t("change_fields.fields.change_approval_status"), value: "approval_status_name".freeze, alias: "status_approval".freeze, selected: false},
      {label: Itil::ChangeField.change_fields_custom_labels[:change_window], value: "change_window_name".freeze, selected: false}
    ]).concat(common_csv_headers)
    results << { label: I18n.t('export_data.fields.planned_effort'), value: 'planned_effort', selected: false } if Account.current.workload_management_enabled?
    results.concat(change_v2_headers)
    results
  end
  
  def self.release_csv_headers
    results = ([
      {:label => I18n.t("release_fields.fields.release_id"), :value => "display_id".freeze, :selected => true},
      {label: I18n.t("release_fields.fields.status"), value: "status_name".freeze, alias: "status".freeze, selected: true},
      {label: I18n.t("release_fields.fields.priority"), value: "priority_name".freeze, alias: "priority".freeze, selected: false},
      {:label => I18n.t("release_fields.fields.release_type"), :value => "rel_type_name".freeze, alias: "release_type".freeze, :selected => false},
      {:label => I18n.t("release_fields.fields.planned_start_date"), :value => "planned_start_date".freeze, :selected => false},
      {:label => I18n.t("release_fields.fields.completed_time"), :value => "completed_at".freeze, :selected => false},
      {:label => I18n.t("release_fields.fields.planned_end_date"), :value => "planned_end_date".freeze, :selected => false},
    ]).concat(common_csv_headers)
    results << { label: I18n.t('export_data.fields.planned_effort'), value: 'planned_effort', selected: false } if Account.current.workload_management_enabled?
    results
  end

  def self.ci_csv_headers
    fields = [
      {:label => I18n.t("export_data.fields.ci.display_name"), :value => "name".freeze, :selected => true},
      {label: I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("export_data.fields.ci.ci_type")), value: "ci_type_name".freeze, selected: true},
      {:label => I18n.t("export_data.fields.ci.description"), :value => "description".freeze, :selected => false},
      {:label => I18n.t("export_data.fields.ci.asset_tag"), :value => "asset_tag".freeze, :selected => false},
      {:label => I18n.t("export_data.fields.ci.impact"), :value => "business_impact".freeze, :selected => true},
      {:label => I18n.t("export_data.fields.ci.used_by"), :value => "used_by_email".freeze, :selected => true},
      {:label => I18n.t("export_data.fields.ci.department"), :value => "department_name".freeze, :selected => false},
      {:label => I18n.t("export_data.fields.ci.managed_by"), :value => "managed_by_email".freeze, :selected => false},
      {:label => I18n.t("export_data.fields.ci.assigned_on"), :value => "assigned_on".freeze, :selected => false},
      {:label => I18n.t("export_data.fields.ci.location"), :value => "location_name".freeze, :selected => false},
      {label: I18n.t("export_data.fields.ci.group"), value: "group_name".freeze, selected: false},
      {label: I18n.t("ci_type_fields.default_end_of_life"), value: "end_of_life".freeze, selected: false}
    ]
    fields.insert(2, { label: I18n.t("export_data.fields.ci.workspace"), value: "workspace_id".freeze, selected: false }) if Account.current.multi_workspace_mode?
    fields
   end

    def self.product_csv_headers
    [
      {label: I18n.t("itil.product.name"), value: "name".freeze, selected: true},
      {label: I18n.t('export_data.fields.products.ci_type'), value: "ci_type".freeze, selected: true},
      {label: I18n.t("itil.product.product_list.manufacturer"), value: "manufacturer".freeze, selected: true},
      {label: I18n.t("itil.product.product_list.status"), value: "status".freeze, selected: false},
      {label: I18n.t("itil.product.acq_mode"), value: "acq_mode".freeze, selected: true},
      {label: I18n.t("itil.product_type.depreciation_type"), value: "depreciation_id".freeze, selected: true},
      {label: I18n.t("itil.product.description"), value: "description".freeze, selected: false}
    ]
    end

   def self.contract_csv_headers
    [
      {label: I18n.t('export_data.fields.ci.display_name'), value: 'name'.freeze},
      {label: I18n.t('export_data.fields.contract.contract_id'), value: 'contract_id'.freeze},
      {label: I18n.t('export_data.fields.contract.type'), value: 'type'.freeze},
      {label: I18n.t('export_data.fields.contract.vendor'), value: 'vendor_name'.freeze},
      {label: I18n.t('export_data.fields.contract.description'), value: 'description'.freeze},
      {label: I18n.t('export_data.fields.contract.approver'), value: 'approver'.freeze},
      {label: I18n.t('export_data.fields.contract.cost'), value: 'cost'.freeze},
      {label: I18n.t('export_data.fields.contract.status'), value: 'status'.freeze},
      {label: I18n.t('export_data.fields.contract.renewal_status'), value: 'renewal_status'.freeze},
      {label: I18n.t('export_data.fields.contract.license_count'), value: 'license_count'.freeze},
      {label: I18n.t('export_data.fields.contract.license_type'), value: 'license_type'.freeze},
      {label: I18n.t('export_data.fields.contract.license_key'), value: 'license_key'.freeze},
      {label: I18n.t('export_data.fields.contract.start_date'), value: 'start_date'.freeze},
      {label: I18n.t('export_data.fields.contract.end_date'), value: 'end_date'.freeze},
      {label: I18n.t('export_data.fields.contract.created_by'), value: 'requester'.freeze},
      {label: I18n.t('export_data.fields.contract.comments'), value: 'comments'.freeze},
      {label: I18n.t('export_data.fields.contract.notify_expiry'), value: 'notify_expiry'.freeze},
      {label: I18n.t('export_data.fields.contract.notify_before'), value: 'notify_before'.freeze},
      {label: I18n.t('export_data.fields.contract.to_emails'), value: 'to_emails'.freeze},
      {label: I18n.t('export_data.fields.contract.expiry_notified'), value: 'expiry_notified'.freeze},
      {label: I18n.t('export_data.fields.contract.group'), value: 'group'.freeze},
      {label: I18n.t('export_data.fields.contract.workspace'), value: 'workspace'.freeze}
    ]
   end

  def self.cab_csv_headers
    [
      { label: I18n.t('export_data.fields.cab.cab_name'), value: 'name'.freeze, selected: true },
      { label: I18n.t('export_data.fields.cab.description'), value: 'description'.freeze, selected: true },
      { label: I18n.t('export_data.fields.cab.member_name'), value: 'member_name'.freeze, selected: true },
      { label: I18n.t('export_data.fields.cab.member_email'), value: 'member_email'.freeze, selected: true },
      { label: I18n.t('export_data.fields.cab.date_added'), value: 'date_added'.freeze, selected: true }
    ]
  end
end
