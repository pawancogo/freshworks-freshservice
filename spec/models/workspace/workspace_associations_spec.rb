# frozen_string_literal: false
require 'spec_helper'

RSpec.describe Workspace, type: :model do
  include WorkspaceTestHelper
  describe '#portals and #portal (Workspace::Associations lines 169-176)' do

    let(:account) { @account }
    let(:workspace) { create_workspace({}) }
    let(:portal) do
      p = Portal.new(name: 'P', account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com")
      allow(p).to receive(:create_cert).and_return(true)
      allow(p).to receive(:enqueue_ssl_status_poller).and_return(true)
      p.save!
      p
    end

    it '#portals returns all portal settings mapped to portals (line 175 branch coverage)' do
      WorkspaceSharedSetting.create!(
        account_id: account.id,
        workspace_id: workspace.display_id,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: portal.id,
        created_by: account.users.first&.id || 1
      )
      expect(workspace.portals).to eq([portal])
    end

    it '#portals filters out settings whose setting is nil (line 175 filter_map branch)' do
      WorkspaceSharedSetting.create!(
        account_id: account.id,
        workspace_id: workspace.display_id,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: 999_999,
        created_by: account.users.first&.id || 1
      )
      expect(workspace.portals).to eq([])
    end

    it '#portal returns first portal when workspace has portal mapping' do
      WorkspaceSharedSetting.create!(
        account_id: account.id,
        workspace_id: workspace.display_id,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: portal.id,
        created_by: account.users.first&.id || 1
      )
      expect(workspace.portal).to eq(portal)
    end

    it '#portal returns nil when workspace has no portal mapping' do
      expect(workspace.portal).to be_nil
    end
  end

  describe 'associations' do
    it { is_expected.to have_many(:users).through(:workspace_privileges) }
    it { is_expected.to have_many(:agents).conditions(users: { helpdesk_agent: true, deleted: false }).through(:users) }
    it { is_expected.to have_many(:workspace_privileges).class_name('WorkspacePrivilege').dependent(:destroy).inverse_of(:workspace).with_primary_key(:display_id) }
    it { is_expected.to have_many(:all_users).class_name('User').through(:workspace_privileges).source(:user) }
    it { is_expected.to have_many(:all_agents).class_name('Agent').through(:all_users).source(:agent) }
    it { is_expected.to have_one(:workspace_logo).class_name('Helpdesk::Attachment').conditions(description: 'workspace_logo').dependent(:destroy).inverse_of(:attachable) }
    it { is_expected.to have_many(:ticket_field_mappings).class_name('Helpdesk::TicketFieldWsMapping').dependent(:delete_all) }
    it { is_expected.to have_many(:cmdb_applications).class_name('Cmdb::Application').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:itil_field_mappings).class_name('Itil::CustomFormFieldWsMapping').with_primary_key(:display_id).dependent(:delete_all) }
    it { is_expected.to have_many(:change_templates).class_name('Itil::FormTemplate').conditions(template_type: Itil::FormTemplate::PARENT_TEMPLATES[:change]).with_primary_key(:display_id) }
    it { is_expected.to have_many(:ticket_templates).class_name('Itil::FormTemplate').conditions(template_type: Itil::FormTemplate::PARENT_TEMPLATES[:ticket]).with_primary_key(:display_id) }
    it { is_expected.to have_many(:solution_categories).class_name('Solution::Category').inverse_of(:workspace).with_foreign_key(:workspace_id).with_primary_key(:display_id) }
    it { is_expected.to have_many(:solution_folders).class_name('Solution::Folder').inverse_of(:workspace).with_foreign_key(:workspace_id).with_primary_key(:display_id) }
    it { is_expected.to have_many(:solution_articles).class_name('Solution::Article').inverse_of(:workspace).with_foreign_key(:workspace_id).with_primary_key(:display_id) }
    it { is_expected.to have_many(:announcements).class_name('Itil::Announcement').dependent(:destroy).inverse_of(:workspace) }
    it { is_expected.to have_many(:purchase_orders).class_name('Pom::PurchaseOrder').inverse_of(:workspace) }
    it { is_expected.to have_many(:itil_changes).class_name('Itil::Change').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:releases).class_name('Itil::Release').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:problems).class_name('Itil::Problem').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:itil_tasks).class_name('Itil::ItTask').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:tickets).class_name('Helpdesk::Ticket').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:flexifield_def_entries).class_name('FlexifieldDefEntry').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:cmdb_contracts).class_name('Cmdb::Contract').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:cmdb_locations).class_name('Cmdb::Location').with_primary_key(:display_id) }
    it { is_expected.to have_many(:departments).class_name('Itil::Department').with_primary_key(:display_id) }
    it { is_expected.to have_many(:groups).with_primary_key(:display_id).with_foreign_key(:workspace_id) }
    it { is_expected.to have_many(:agent_groups).class_name('AgentGroup').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:business_calendar).class_name('BusinessCalendar') }
    it { is_expected.to have_many(:ws_business_calendars).class_name('BusinessCalendar').with_primary_key(:display_id) }
    it { is_expected.to have_many(:all_business_calendars).class_name('BusinessCalendar') }
    it { is_expected.to have_many(:sla_policies).class_name('Helpdesk::SlaPolicy').inverse_of(:workspace) }
    it { is_expected.to have_many(:ws_sla_policies).class_name('Helpdesk::SlaPolicy').conditions(deleted: false, policy_type: BaseLevelAgreement::POLICY_TYPE_SLA).with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:stateflows).class_name('StateMachine::StateFlow').with_primary_key(:display_id).with_foreign_key(:workspace_id) }
    it { is_expected.to have_many(:all_workflows).class_name('Workflow::WfBase') }
    it { is_expected.to have_many(:workflows).class_name('Workflow::WfBase') }
    it { is_expected.to have_many(:ws_workflows).class_name('Workflow::WfBase').with_primary_key(:display_id) }
    it { is_expected.to have_many(:ws_all_workflows).class_name('Workflow::WfBase').conditions('status != Workflow::STATES[:archive]').order('position ASC').with_primary_key(:display_id) }
    it { is_expected.to have_many(:itil_credentials).class_name('Itil::Credentials') }
    it { is_expected.to have_many(:ws_itil_credentials).class_name('Itil::Credentials').order('created_at asc').with_primary_key(:display_id) }
    it { is_expected.to have_many(:catalog_items).class_name('Catalog::Item').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:catalog_categories).class_name('Catalog::Category').order(:position).with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:business_rules).class_name('BusinessRule') }
    it { is_expected.to have_many(:ws_business_rules).class_name('BusinessRule').with_primary_key(:display_id) }
    it { is_expected.to have_many(:email_notifications).class_name('Itil::EmailNotification').with_primary_key(:display_id) }
    it { is_expected.to have_many(:sw_email_notifications).class_name('Itil::EmailNotification') }
    it { is_expected.to have_many(:schedules).class_name('Itil::Schedule').with_primary_key(:display_id).with_foreign_key(:workspace_id) }
    it { is_expected.to have_one(:priority_matrix).class_name('PriorityMatrix').with_primary_key(:display_id).with_foreign_key(:workspace_id) }
    it { is_expected.to have_many(:config_items).class_name('Cmdb::ConfigItem').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:surveys).class_name('Survey') }
    it { is_expected.to have_many(:ws_surveys).class_name('Survey').with_primary_key(:display_id) }
    it { is_expected.to have_many(:supervisor_rules).class_name('VaRule') }
    it { is_expected.to have_many(:all_supervisor_rules).class_name('VaRule') }
    it { is_expected.to have_many(:ws_supervisor_rules).class_name('VaRule').with_primary_key(:display_id) }
    it { is_expected.to have_many(:change_windows).class_name('Itil::ChangeWindow').with_primary_key(:display_id) }
    it { is_expected.to have_many(:business_objects).class_name('Itil::BusinessObject').inverse_of(:workspace) }
    it { is_expected.to have_many(:ws_business_objects).class_name('Itil::BusinessObject').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:all_email_configs).class_name('EmailConfig').order(:name).with_primary_key(:display_id).with_foreign_key(:workspace_id) }
    it { is_expected.to have_many(:email_configs).class_name('EmailConfig').conditions(active: true).with_primary_key(:display_id).with_foreign_key(:workspace_id) }
    it { is_expected.to have_many(:global_email_configs).class_name('EmailConfig').conditions(department_id: nil).order('primary_role desc').with_primary_key(:display_id).with_foreign_key(:workspace_id) }
    it { is_expected.to have_one(:primary_email_config).class_name('EmailConfig').conditions(primary_role: true, department_id: nil).with_primary_key(:display_id).with_foreign_key(:workspace_id) }
    it { is_expected.to have_many(:ola_policies).class_name('Helpdesk::OlaPolicy').inverse_of(:workspace) }
    it { is_expected.to have_many(:ws_ola_policies).class_name('Helpdesk::OlaPolicy').conditions(deleted: false, policy_type: BaseLevelAgreement::POLICY_TYPE_OLA).with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:default_olas).class_name('Helpdesk::OlaPolicy').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:scn_automations).class_name('ScenarioAutomation').conditions(rule_type: Va::Config::SCENARIO_AUTOMATION).with_primary_key(:display_id).with_foreign_key(:workspace_id) }
    it { is_expected.to have_many(:all_scn_automations).class_name('VaRule').conditions(rule_type: Va::Config::SCENARIO_AUTOMATION).with_primary_key(:display_id).with_foreign_key(:workspace_id) }
    it { is_expected.to have_many(:canned_response_folders).class_name('Admin::CannedResponses::Folder').order('folder_type , name').with_primary_key(:display_id).with_foreign_key(:workspace_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:canned_responses).class_name('Admin::CannedResponses::Response').order(:title).with_primary_key(:display_id).with_foreign_key(:workspace_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:tags).class_name('Helpdesk::Tag').through(:tag_uses) }
    it { is_expected.to have_many(:tag_uses).class_name('Helpdesk::TagUse').inverse_of(:workspace) }
    it { is_expected.to have_many(:ws_tags).class_name('Helpdesk::Tag').through(:ws_tag_uses).source(:tags) }
    it { is_expected.to have_many(:ws_tag_uses).class_name('Helpdesk::TagUse').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:technicians).class_name('User').conditions(helpdesk_agent: true, deleted: false).through(:workspace_privileges).source(:user) }
    it { is_expected.to have_many(:communications).class_name('Communication::CommunicationMessage').with_primary_key(:display_id).dependent(:destroy).inverse_of(:workspace) }
    it { is_expected.to have_many(:communication_channels).class_name('Communication::CommunicationChannel').with_primary_key(:display_id).dependent(:destroy).inverse_of(:workspace) }
    it { is_expected.to have_many(:schema_less_tickets).through(:tickets) }
    it { is_expected.to have_one(:workspace_strategy).class_name('WorkspaceStrategy').with_primary_key(:display_id).dependent(:destroy).inverse_of(:workspace) }
    it { is_expected.to have_many(:assignment_policies).class_name('IntelligentAssignment::Policy').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:workspace_shared_settings).class_name('WorkspaceSharedSetting').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:portal_settings).class_name('WorkspaceSharedSetting').with_primary_key(:display_id).with_foreign_key(:workspace_id).inverse_of(:workspace) }
  end

end
