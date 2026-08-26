# frozen_string_literal: true

class AuditLog::Transformer

  OBJECT_TYPE_VS_TRANSFORMER = {
    account: AuditLog::Transformers::Account,
    user: AuditLog::Transformers::User,
    agent: AuditLog::Transformers::Agent,
    workspace_privilege: AuditLog::Transformers::Agent,
    group: AuditLog::Transformers::Group,
    "plans & billing": AuditLog::Transformers::Subscription,
    change_field: AuditLog::Transformers::ChangeConfig,
    change_lifecycle: AuditLog::Transformers::ChangeConfig,
    sandbox_job: AuditLog::Transformers::SandboxJob,
    sla_policy: AuditLog::Transformers::SlaPolicy,
    workflow: AuditLog::Transformers::Workflow,
    workspace: AuditLog::Transformers::Workspace,
    ola_policy: AuditLog::Transformers::OlaPolicy,
    contact_field: AuditLog::Transformers::ContactField,
    oncall: AuditLog::Transformers::Oncall,
    user_field_group: AuditLog::Transformers::UserFieldGroup,
    itil_department: AuditLog::Transformers::Department,
    departmentformfield: AuditLog::Transformers::DepartmentField,
    catalog_item: AuditLog::Transformers::ServiceCatalog,
    catalog_category: AuditLog::Transformers::ServiceCatalog,
    cmdb_applicationformfield: AuditLog::Transformers::CustomField,
    pom_purchaseorderformfield: AuditLog::Transformers::CustomField,
    data_export: AuditLog::Transformers::ExportTransformer::Export,
    itil_requestergroup: AuditLog::Transformers::RequesterGroup,
    emailconfig: AuditLog::Transformers::EmailSettingsAndMailboxes,
    statemachine_stateflow: AuditLog::Transformers::ChangeLifecycle,
    credential: AuditLog::Transformers::Credential,
    scenarioautomation: AuditLog::Transformers::ScenarioAutomation,
    itil_vendorformfield: AuditLog::Transformers::VendorField,
    document_template: AuditLog::Transformers::DocumentTemplate,
    checklist_template: AuditLog::Transformers::ChecklistTemplate,
    checklist_template_mapping: AuditLog::Transformers::ChecklistTemplateMapping,
    itil_formtemplate: AuditLog::Transformers::FormTemplate,
    project: AuditLog::Transformers::NewGenProject,
    csat_surveytrigger:  AuditLog::Transformers::Csat::SurveyTrigger,
    _config: AuditLog::Transformers::Config,
    admin_cannedresponses_response: AuditLog::Transformers::CannedResponse,
    cmdb_contracttype: AuditLog::Transformers::ContractType,
    businesscalendar: AuditLog::Transformers::BusinessCalendar,
    csat_survey: AuditLog::Transformers::Csat::Survey,
    itil_emailnotification: AuditLog::Transformers::EmailNotifications,
    sr_multi_lingual: AuditLog::Transformers::MultiLingual,
    cmdb_location: AuditLog::Transformers::Location,
    itil_product: AuditLog::Transformers::Product,
    scoreboardlevel: AuditLog::Transformers::Leaderboard,
    scoreboardrating: AuditLog::Transformers::Leaderboard,
    itil_vendor: AuditLog::Transformers::Vendor,
    prioritymatrix: AuditLog::Transformers::PriorityMatrix,
    cmdb_finance_depreciation: AuditLog::Transformers::Depreciation,
    role: AuditLog::Transformers::Role,
    cmdb_relationshiptype: AuditLog::Transformers::RelationshipType,
    shared_field: AuditLog::Transformers::ReferenceForm::SharedField,
    freshworkssupport: AuditLog::Transformers::FreshworksSupport,
    alertformfield: AuditLog::Transformers::AlertFormField,
    assignment_policy: AuditLog::Transformers::AssignmentPolicy,
    itil_delegation: AuditLog::Transformers::UserDelegation,
    agent_skill: AuditLog::Transformers::AgentSkill,
    stakeholder: AuditLog::Transformers::JourneyStakeholder,
    phase: AuditLog::Transformers::JourneyPhase,
    journey: AuditLog::Transformers::Journey,
    activity: AuditLog::Transformers::Activity,
    risk_profile: AuditLog::Transformers::RiskProfile,
    risk_policy: AuditLog::Transformers::RiskPolicy,
    service_health: AuditLog::Transformers::ServiceHealthMonitoring::BusinessService,
    portal: AuditLog::Transformers::Portal
  }

  # not used?
  # OBJECT_TYPE_VS_MODEL = {
  #   account: Account,
  #   agent: Agent,
  #   group: Group,
  #   "plans & billing": Subscription
  # }

  def initialize(response)
    @entries = response['data'].map do |entry|
      entry.deep_symbolize_keys
    end
    @workspace_logo ||= {}
    @freshworks_agent_ids ||= fetch_freshworks_agent_ids
    @next_page_token = next_page_token(response['links'])
  end

  # dummy entry:
  # {
  #   "links": [],
  #   "data": [
  #       {
  #           "timestamp": 1517297949312,
  #           "action": "create",
  #           "actor": {
  #               "type": "0",
  #               "id": "1"
  #           },
  #           "content": {
  #               "type": "agent",
  #               "properties": {
  #                   "actor": {
  #                       "name": "bigtime"
  #                   },
  #                   "name": "hellboy",
  #                   "email": "hellboy@gmail.com",
  #                   "id": 13,
  #                   "ip_address": "127.0.0.1"
  #               },
  #               "changes": {
  #                   "id": [ null, 1],
  #                   "account_id": [ null, 1 ]
  #               }
  #           }
  #       }
  #   ]
  # }

  def transform
    audit_data = @entries.map do |entry|
      transformer_class = transformer_for(entry)
      next if transformer_class.nil?
      begin
        transform_data = transformer_class.new(entry, { workspace_logo: @workspace_logo, freshworks_agent_ids: @freshworks_agent_ids }).transform
      rescue => e
        Rails.logger.error "Error transforming audit log entry: #{entry}. error: #{e.message}, trace: #{e.backtrace.join("\n")}"
        next
      end
      next unless transform_data
      workspace_data = transform_data.dig(:workspace)
      workspace_id = workspace_data.dig(:workspace_id)
      @workspace_logo[workspace_id] = { workspace_logo: workspace_data[:workspace_logo], logo_id: workspace_data[:logo_id],
                                        logo_icon: workspace_data[:logo_icon] } if workspace_id.present? && @workspace_logo[workspace_id].nil?
      transform_data
    end
    {
      data: audit_data.reject(&:nil?),
      next_page_token: @next_page_token
    }
  end

  private
  def transformer_for(entry)
    type_key = entry.dig(:content, :type).presence || entry.dig(:object, :type).presence
    return nil if type_key.blank?

    OBJECT_TYPE_VS_TRANSFORMER[type_key.to_s.to_sym]
  end

  def fetch_freshworks_agent_ids
    Account.current && Account.current.agents.freshworks_support_agents.pluck(:user_id)
  end

  def next_page_token(links)
    next_page_url = links.select { |link| link["rel"] == "next" }.first['href'] rescue ""
    return nil if next_page_url.blank?
    CGI.parse(URI(next_page_url).query.to_s)['nextToken'].first
  end
end
