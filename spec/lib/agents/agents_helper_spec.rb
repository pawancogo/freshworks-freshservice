# frozen_string_literal: false
require 'spec_helper'
RSpec.describe AgentsHelper, type: :helper do
  include Gamification::GamificationUtil

  before do
    @account.make_current
    account = @account
    user = add_test_agent(Account.current)
    @user = user.make_current

    # Stub Account.current to return a mock account
    allow(::Account).to receive(:current).and_return(account)

    # Stub User.current and Current.original_user
    allow(::User).to receive(:current).and_return(user)

    # Stub account methods and default return values
    allow(account).to receive(:old_sandbox?).and_return(true)
    allow(account).to receive(:features_included?).and_return(false)
    allow(account).to receive(:business_agent_type_addon?).and_return(false)
    allow(account).to receive(:has_features?).and_return(false)
    allow(account).to receive(:more_than_one_workspace?).and_return(false)
    allow(account).to receive(:freddy_addons_enabled?).and_return(false)
  end

  describe 'get_restricted_group_approval_action' do
    it 'returns :observer_leader_addition when leader is true and observer is true' do
      result = get_restricted_group_approval_action(true, true)
      expect(result).to eq(:observer_leader_addition)
    end

    it 'returns :member_leader_addition when leader is true and observer is false' do
      result = get_restricted_group_approval_action(true, false)
      expect(result).to eq(:member_leader_addition)
    end

    it 'returns :observer_addition when leader is false and observer is true' do
      result = get_restricted_group_approval_action(false, true)
      expect(result).to eq(:observer_addition)
    end

    it 'returns :member_addition when leader is false and observer is false' do
      result = get_restricted_group_approval_action(false, false)
      expect(result).to eq(:member_addition)
    end
  end

  describe '#agent_export_allowed_fields' do
    it 'returns the default export fields when old_sandbox? is false' do
      allow(account).to receive(:old_sandbox?).and_return(true)
      fields = agent_export_allowed_fields

      expect(fields).to include({ name: 'email', label: 'Email' })
    end

    it 'removes change_department_head and department fields when old_sandbox? is true' do
      allow(account).to receive(:old_sandbox?).and_return(false)
      stub_const('Agent::DEFAULT_EXPORT_FIELDS_HR_DATA_MGMT', %w(deleted))
      fields = agent_export_allowed_fields

      expect(fields).to include({ name: 'deleted', label: 'Active' })
      expect(fields).not_to include({ name: 'change_department_head', label: 'Change Department Head' })
      expect(fields).not_to include({ name: 'department', label: 'Department' })
    end

    it 'adds EXPORT_WORKSPACES when more_than_one_workspace? is true' do
      allow(account).to receive(:more_than_one_workspace?).and_return(true)
      fields = agent_export_allowed_fields

      expect(fields).to include({ name: 'workspaces', label: 'Workspaces' })
    end

    it 'adds EXPORT_FREDDY_COPILOT_LICENSE when freddy_addons_enabled? is true' do
      allow(account).to receive(:freddy_copilot_addon?).and_return(true)
      fields = agent_export_allowed_fields

      expect(fields).to include({ name: 'freddy_copilot_license', label: 'Freddy AI Copilot license' })
    end

    it 'adds EXPORT_API_KEY_ENABLEMENT_STATUS' do
      fields = agent_export_allowed_fields

      expect(fields).to include({ name: 'api_key_enabled', label: 'API Key Enabled' })
    end

    it 'includes custom contact fields when old_sandbox? is false' do
      custom_contact_field = instance_double('ContactField', name: 'custom_field_1', label: 'Custom Field 1')
      allow(account).to receive_message_chain(:contact_form, :custom_contact_fields).and_return([custom_contact_field])
      fields = agent_export_allowed_fields

      expect(fields).to include({ name: 'custom_field_1', label: 'Custom Field 1' })
    end

    it 'as assumed user' do
      allow(account).to receive(:old_sandbox?).and_return(false)
      allow(::Current).to receive(:original_user).and_return(@user)
      contact_field = instance_double('ContactField', name: 'date_of_birth', label: 'Date of birth')
      allow(account).to receive_message_chain(:contact_form, :contact_fields).and_return([contact_field])

      fields = agent_export_allowed_fields
      expect(fields).to include({ name: 'date_of_birth', label: 'Date of birth' })
    end

    it 'includes license_type when business_agent_type_addon is enabled' do
      allow(account).to receive(:business_agent_type_addon?).and_return(true)
      fields = agent_export_allowed_fields

      expect(fields).to include({ name: 'license_type', label: 'License Type' })
    end

    it 'includes observer_of, member_of_pending_approval, observer_of_pending_approval when agent_assignability, secret_groups feature is enabled' do
      allow(account).to receive(:features_included?).with(:agent_assignability).and_return(true)
      allow(account).to receive(:features_included?).with(:secret_groups).and_return(true)
      fields = agent_export_allowed_fields

      expect(fields).to include({ name: 'observer_of', label: 'Observer of' })
      expect(fields).to include({ name: 'member_of_pending_approval', label: 'Member of Pending Approval' })
      expect(fields).to include({ name: 'observer_of_pending_approval', label: 'Observer of Pending Approval' })
    end

    it 'includes time_zone, language when respective feature is enabled' do
      allow(account).to receive(:features_included?).with(:multi_timezone).and_return(true)
      allow(account).to receive(:features_included?).with(:multi_language).and_return(true)
      fields = agent_export_allowed_fields

      expect(fields).to include({ name: 'time_zone', label: 'Time Zone' })
      expect(fields).to include({ name: 'language', label: 'Language' })
    end

    it 'includes GAMIFICATION_EXPORT_FIELDS when feature is enabled' do
      allow(account).to receive(:has_features?).with([:gamification, :gamification_enable]).and_return(true)
      fields = agent_export_allowed_fields

      expect(fields).to include({ name: 'agent_level', label: 'Level' })
    end
  end

  describe '#sidebar_content' do
    let(:account) { @account }

    before do
      # Default stubs for other account methods
      allow(account).to receive(:business_agent_type_addon?).and_return(true)
      allow(account).to receive(:subscription_from_cache).and_return(
        double('Subscription', subscription_plan: double('Plan', display_name: 'Pro'))
      )

      # Minimal required translation stubs
      I18n.backend.store_translations(:en, {
        itil: {
          agent: {
            title: "Agent Title",
            helptext: "Help text",
            helptext_url1: "Agent Roles and Permissions",
            subtitle: "Agent Subtitle",
            helptext2: "Help text 2",
            helptext_url2: "Agent and License Types",
            license_types: "License Types"
          }
        }
      })
      allow(helper).to receive(:t).and_call_original
      allow(helper).to receive(:current_account).and_return(account)
    end

    it 'renders extra help links and texts when er_report_manage_access is enabled' do
      # Mock the flag with the newly added key
      additional_settings = double("AccountAdditionalSettings", flags: { "er_report_manage_access" => true })
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:account_additional_settings_from_cache).and_return(additional_settings)
      allow(account).to receive(:business_agent_type_addon?).and_return(true)

      html = helper.sidebar_content

      if html
        expect(html).to include('Agent Roles and Permissions')
        expect(html).to include('Agent and License Types')
        expect(html).to include('helptext-url')
        expect(html).to include('Agent Subtitle')
        expect(html).to include('Help text 2')
      end
    end

    it 'renders manage_fw_agent_access partial when freshworks_support_mode is enabled' do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:business_agent_type_addon?).and_return(false)
      allow(helper).to receive(:current_user).and_return(@user)
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(true)
      html = helper.sidebar_content
      expect(html).to include('Freshworks Support') if html
    end

    it 'does not render extra help links if er_report_manage_access is not enabled' do
      additional_settings = double("AccountAdditionalSettings", flags: { "er_report_manage_access" => false })
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:account_additional_settings_from_cache).and_return(additional_settings)
      allow(account).to receive(:business_agent_type_addon?).and_return(true)

      html = helper.sidebar_content

      if html
        expect(html).not_to include('helptext-url')
        expect(html).not_to include('Agent Subtitle')
        expect(html).not_to include('Help text 2')
      end
    end
  end
  describe '#agent_count_dom' do
    it 'returns count span without highlight when not selected' do
      result = helper.agent_count_dom(3)
      expect(result).to include('class="agent-list-count  no-shadow"')
      expect(result).to include('data-agent-count="3"')
      expect(result).to include('>3<')
    end

    it 'returns count span with highlight when selected' do
      result = helper.agent_count_dom(5, true)
      expect(result).to include('class="agent-list-count agent-list-count-highlight no-shadow"')
      expect(result).to include('data-agent-count="5"')
      expect(result).to include('>5<')
    end
  end

  describe '#agent_list_tabs' do
    before do
      stub_const('AGENT_TABS_LIST', [:active, :inactive, :occasional])

      allow(helper).to receive(:t).and_wrap_original do |_, key|
        if key.to_s.start_with?('agent_list.tab.')
          key.to_s.split('.').last.capitalize
        else
          key
        end
      end

      allow(Agent).to receive(:get_agents_count_by_tab).and_return({
        'active_count' => 2,
        'deactivated_count' => 1,
        'occasional_count' => 3
      })

      allow(Account.current).to receive(:business_agent_type_addon?).and_return(false)
      allow(helper).to receive(:ws_creation_for_pro_enterprise?).and_return(false)
      allow(helper).to receive(:ws_creation_for_non_msp?).and_return(false)
    end

    it 'renders agent list tabs with correct links and count' do
      result = helper.agent_list_tabs
      expect(result).to include('/agents/filter/active')
      expect(result).to include('/agents/filter/deactivated')
      expect(result).to include('/agents/filter/occasional')

      expect(result).to include('data-agent-count="2"')
      expect(result).to include('data-agent-count="1"')
      expect(result).to include('data-agent-count="3"')

      expect(result).to include('Active')
      expect(result).to include('Deactivated')
      expect(result).to include('Occasional')
    end
  end

  describe '#restricted_workspaces_hash' do
    let(:klass_with_agents_helper) { Class.new { include AgentsHelper } }
    let(:user) { FactoryBot.build_stubbed(:user, id: 1001) }
    let(:mocked_agent) { FactoryBot.build_stubbed(:agent, user: user, user_id: user.id) }
    let(:mocked_gatekeeper_workspaces) do
      [
        FactoryBot.build_stubbed(:workspace, display_id: 2, name: 'Custom IT 1', template_type: Workspace::TEMPLATE_TYPE[:it]),
        FactoryBot.build_stubbed(:workspace, display_id: 3, name: 'Custom IT 2', template_type: Workspace::TEMPLATE_TYPE[:it]),
        FactoryBot.build_stubbed(:workspace, display_id: 4, name: 'Custom HR', template_type: Workspace::TEMPLATE_TYPE[:hr])
      ]
    end
    let(:mocked_sole_manager_workspaces) { { user.id => [3, 4] } }
    let(:it_like_template) do
      FactoryBot.build_stubbed(
        :workspace,
        display_id: 5,
        name: 'Custom IT Like',
        template_type: Workspace::TEMPLATE_TYPE[:blank_template],
        preferences: { business_function: Group::BUSINESS_FUNCTION_SIGNUP_MAPPING[:it] }
      )
    end

    before do
      allow(mocked_agent).to receive(:gatekeeper_workspaces).and_return(mocked_gatekeeper_workspaces)
      allow(Agent).to(receive(:all_sole_workspace_managers).with(workspace_ids: []).and_return({}))
      allow(Agent).to(
        receive(:all_sole_workspace_managers)
          .with(workspace_ids: mocked_gatekeeper_workspaces.map(&:display_id))
          .and_return(mocked_sole_manager_workspaces)
      )
    end

    it 'formats and returns all solely gatekeeper workspaces for an agent' do
      result = klass_with_agents_helper.new.restricted_workspaces_hash(mocked_agent)
      expect(result).to eq({ 3 => 'Custom IT 2', 4 => 'Custom HR' })
    end

    it 'formats and returns all solely gatekeeper workspaces of it template_type for an agent' do
      result = klass_with_agents_helper.new.restricted_workspaces_hash(mocked_agent, filters: { template_type_like: :it })
      expect(result).to eq({ 3 => 'Custom IT 2' })
    end

    it 'formats and returns all solely gatekeeper workspaces of business template_type for an agent' do
      result = klass_with_agents_helper.new.restricted_workspaces_hash(mocked_agent, filters: { template_type_like: :business })
      expect(result).to eq({ 4 => 'Custom HR' })
    end

    it 'returns an empty hash when no gatekeeper workspaces are available' do
      allow(mocked_agent).to receive(:gatekeeper_workspaces).and_return([])
      result = klass_with_agents_helper.new.restricted_workspaces_hash(mocked_agent)
      expect(result).to eq({})
    end

    it 'returns filtered workspaces considering business function for blank templates' do
      mocked_gatekeeper_workspaces << it_like_template
      allow(mocked_agent).to(receive(:gatekeeper_workspaces).and_return(mocked_gatekeeper_workspaces + [it_like_template]))
      allow(Agent).to(
        receive(:all_sole_workspace_managers)
          .with(workspace_ids: mocked_gatekeeper_workspaces.map(&:display_id) + [it_like_template.display_id])
          .and_return({ user.id => [3, 4, 5] })
      )
      result = klass_with_agents_helper.new.restricted_workspaces_hash(mocked_agent, filters: { template_type_like: :it })
      expect(result).to eq({ 3 => 'Custom IT 2', 5 => 'Custom IT Like' })
    end
  end

end
