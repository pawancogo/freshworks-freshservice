# frozen_string_literal: true
require 'spec_helper'

RSpec.describe WorkspaceHelper, type: :helper do
  include WorkspacesHelper
  include ClientHelper

  let(:instance) { Class.new.include(WorkspaceHelper).new }

  before_all do
    @current_workspace = Workspace.primary_workspace
  end

  before do
    allow(instance).to receive(:account).and_return(@account)
    allow(instance).to receive(:current_account).and_return(@account)
  end

  describe '#handle_workspace_im_configuration' do
    before do
      @account.make_current
    end

    context 'when workspace count equals SINGLE_WORKSPACE_LENGTH (2)' do
      it 'removes workspace field configurations for migration' do
        workspaces = [double('Workspace1'), double('Workspace2')]
        allow(@account).to receive(:workspaces_from_cache).and_return(workspaces)
        expect(instance).to receive(:pop_rem_ws_field_configs).with(:remove_configuration)
        instance.send(:handle_workspace_im_configuration)
      end
    end

    context 'when workspace count equals MULTI_WORKSPACE_LENGTH (3)' do
      it 'populates workspace field configurations for new setup' do
        workspaces = [double('Workspace1'), double('Workspace2'), double('Workspace3')]
        allow(@account).to receive(:workspaces_from_cache).and_return(workspaces)
        expect(instance).to receive(:pop_rem_ws_field_configs).with(:populate_configuration)
        instance.send(:handle_workspace_im_configuration)
      end
    end

    context 'when workspace count does not match any condition' do
      it 'skips field configuration entirely' do
        workspaces = [double('Workspace1'), double('Workspace2'), double('Workspace3'), double('Workspace4')]
        allow(@account).to receive(:workspaces_from_cache).and_return(workspaces)
        expect(instance).not_to receive(:pop_rem_ws_field_configs)
        instance.send(:handle_workspace_im_configuration)
      end
    end
  end

  describe '#pop_rem_ws_field_configs' do
    let(:field) { double('Field', workspace_field?: true) }
    let(:service_forms_collection) { double('ServiceFormsCollection') }
    let(:itil_modules_collection) { double('ItilModulesCollection') }

    before do
      @account.make_current
      @current_workspace.make_current if @current_workspace
      stub_const('WorkspaceHelper::SERVICE_FORMS_WITH_WS_FIELD_SUPPORT', ['service_form_1'])
      stub_const('WorkspaceHelper::ITIL_MODS_WITH_WS_FIELD_SUPPORT', ['itil_mod_1'])
      allow(@account).to receive(:global_workspace_from_cache).and_return(@current_workspace)
      allow(@account).to receive(:safe_send).with('service_form_1').and_return([])
      allow(@account).to receive(:safe_send).with('itil_mod_1').and_return(itil_modules_collection)
      allow(itil_modules_collection).to receive(:find_by).with(field_type: 'default_workspace').and_return(nil)
      allow(field).to receive(:safe_send)
      allow(Workspace).to receive(:reset_current)
    end

    context 'when processing service forms with workspace fields' do
      it 'applies configuration operations to workspace-specific fields' do
        allow(@account).to receive(:safe_send).with('service_form_1').and_return(service_forms_collection)
        allow(service_forms_collection).to receive(:fields).and_return([field])
        expect(field).to receive(:safe_send).with(:populate_configuration)
        instance.send(:pop_rem_ws_field_configs, :populate_configuration)
      end
    end

    context 'when processing ITIL modules with workspace fields' do
      it 'applies configuration operations to default workspace fields' do
        allow(itil_modules_collection).to receive(:find_by).with(field_type: 'default_workspace').and_return(field)
        expect(field).to receive(:safe_send).with(:populate_configuration)
        instance.send(:pop_rem_ws_field_configs, :populate_configuration)
      end
    end

    context 'when ensuring workspace context cleanup' do
      it 'resets current workspace context after operations complete' do
        expect(Workspace).to receive(:reset_current)
        expect(@current_workspace).to receive(:make_current).at_least(:once) if @current_workspace
        instance.send(:pop_rem_ws_field_configs, :populate_configuration)
      end
    end
  end

  describe '#notification_attr' do
    let(:user) { User.current }

    before do
      allow(instance).to receive(:account).and_return(@account)
      allow(instance).to receive(:display_id).and_return(123)
    end

    context 'when generating notifications for production environments' do
      before do
        allow(@account).to receive(:is_sandbox_account?).and_return(false)
      end

      it 'generates notification attributes without sandbox context' do
        result, subject = instance.send(:notification_attr, 'archived')
        expect(result[:sandbox_enabled]).to be false
        expect(result[:performed_by]).to eq(user)
        expect(result[:action_key]).to eq('workspace_marked_archived_info')
        expect(result[:workspace_url]).to eq("#{Account.current.full_url}/ws/123/admin/home")
        expect(subject).to eq('mailer_notifier.security_notification.workspace_marked_archived_subject')
      end
    end

    context 'when generating notifications for sandbox environments' do
      let(:prod_account) { instance_double('Account', name: 'Production Account', full_domain: 'prod.freshservice.com') }
      let(:prod_account_id) { 456 }

      before do
        allow(@account).to receive(:is_sandbox_account?).and_return(true)
        allow(@account).to receive(:fetch_prod_account_id).and_return(prod_account_id)
        allow(Sharding).to receive(:select_shard_of).with(prod_account_id).and_yield
        allow(Account).to receive(:fetch_by_id).with(prod_account_id).and_return(prod_account)
      end

      it 'generates notification attributes with sandbox and production context' do
        result, subject = instance.send(:notification_attr, 'published')
        expect(result[:sandbox_enabled]).to be true
        expect(result[:prod_account_name]).to eq('Production Account')
        expect(result[:prod_account_url]).to eq('prod.freshservice.com')
        expect(result[:performed_by]).to eq(user)
        expect(result[:action_key]).to eq('workspace_marked_published_info')
        expect(result[:workspace_url]).to eq("#{Account.current.full_url}/ws/123/admin/home")
        expect(subject).to eq('mailer_notifier.security_notification.workspace_marked_published_subject')
      end

      it 'queries production account details through proper sharding' do
        expect(Sharding).to receive(:select_shard_of).with(prod_account_id)
        expect(Account).to receive(:fetch_by_id).with(prod_account_id)
        instance.send(:notification_attr, 'archived')
      end
    end
  end

  describe '#portal_name' do
    it 'returns portal name when Portal.current is available' do
      allow(Portal).to receive(:current).and_return(double(Portal, name: 'Mocked Portal name'))
      expect(instance.send(:portal_name)).to eq('Mocked Portal name')
    end

    it 'returns account portal name as fallback' do
      allow(Portal).to receive(:current).and_return(nil)
      expect(instance.send(:portal_name)).to eq(@account.portal_name)
    end
  end
  describe '#fetch_workspaces' do
    before do
      allow(AssetHelper).to receive(:cdn_url)
    end

    it 'returns workspaces with multiple privileges' do
      allow(Workspace).to receive(:dropdown_choices_by_privilege).and_return([1, 2])
      expect(instance.send(:fetch_workspaces, :manage_users).length).to eq(3)
    end

    it 'returns workspaces with single privilege' do
      allow(Workspace).to receive(:dropdown_choices_by_privilege).and_return([1])
      expect(instance.send(:fetch_workspaces, :manage_users).length).to eq(1)
    end
  end

  describe '#ws_signup' do
    let(:itsm_workspaces) { double('ActiveRecord::Relation') }

    before do
      allow(instance).to receive(:account).and_return(@account)
      allow(@account).to receive(:itsm_workspaces).and_return(itsm_workspaces)
      allow(itsm_workspaces).to receive(:create!).and_return(double('Workspace'))
    end
    it 'enable_freshid_phase3' do
      allow(@account).to receive(:freshid_v2_key_exists?).and_return(true)
      expect(@account).to receive(:enable_freshid_phase3!)
      expect(itsm_workspaces).to receive(:create!)
      instance.send(:ws_signup, true)
    end

    it 'when msp is false' do
      expect(itsm_workspaces).to receive(:create!).and_return(double('Workspace'))
      expect(@account).not_to receive(:enable_freshid_phase3!)
      instance.send(:ws_signup, false)
    end

    context 'when itsm_change_risk_mgmt? is enabled' do
      it 'includes change_risk_mapping in workspace preferences' do
        allow(@account).to receive(:itsm_change_risk_mgmt?).and_return(true)
        expect(itsm_workspaces).to receive(:create!) do |attrs|
          expect(attrs[:preferences]).to eq(change_risk_mapping: ::Workspace::Constants::DEFAULT_CHANGE_RISK_MAPPING)
        end.and_return(double('Workspace'))
        instance.send(:ws_signup, false)
      end
    end

    context 'when itsm_change_risk_mgmt? is disabled' do
      it 'does not include preferences in workspace attributes' do
        allow(@account).to receive(:itsm_change_risk_mgmt?).and_return(false)
        expect(itsm_workspaces).to receive(:create!) do |attrs|
          expect(attrs).not_to have_key(:preferences)
        end.and_return(double('Workspace'))
        instance.send(:ws_signup, false)
      end
    end

    it 'when msp is true and freshid_v2_key_exists? is false' do
      allow(@account).to receive(:freshid_v2_key_exists?).and_return(false)
      expect(@account).not_to receive(:enable_freshid_phase3!)
      expect(itsm_workspaces).to receive(:create!)
      instance.send(:ws_signup, true)
    end
  end

  describe '#archive_ws_sandbox' do
    let(:workspace) { double('Workspace', display_id: 456) }

    def stub_sandbox_account(workspace_double = nil)
      setup_account_sandbox_stubs
      create_sandbox_account_double(workspace_double)
    end

    private

    def setup_account_sandbox_stubs
      allow(@account).to receive(:has_sandbox?).and_return(true)
      allow(@account).to receive(:sandbox_account_id).and_return(123)
      allow(@account).to receive(:make_current).and_return(@account)
      allow(Account).to receive(:current).and_return(@account)
      allow(Sharding).to receive(:select_sandbox_shard).and_yield
    end

    def create_sandbox_account_double(workspace_double)
      sandbox_account = double('SandboxAccount', workspaces: double('WorkspacesAssociation', find_by: workspace_double))
      allow(sandbox_account).to receive(:make_current).and_return(sandbox_account)
      allow(Account).to receive(:fetch_by_id).with(123).and_return(sandbox_account)
      allow(ActsAsTenant).to receive(:current_tenant=)
      sandbox_account
    end

    context 'when workspace should be archived in sandbox environment' do
      it 'synchronizes workspace archival to sandbox account' do
        sandbox_workspace = double('Workspace')
        allow(sandbox_workspace).to receive(:present?).and_return(true)
        allow(sandbox_workspace).to receive(:make_current)
        stub_sandbox_account(sandbox_workspace)
        expect(sandbox_workspace).to receive(:update).with({ state: Workspace::WORKSPACE_STATE[:archived] })
        instance.send(:archive_ws_sandbox, workspace, { state: Workspace::WORKSPACE_STATE[:archived] })
      end
    end

    context 'when account does not have sandbox environment' do
      it 'skips sandbox synchronization entirely' do
        allow(@account).to receive(:has_sandbox?).and_return(false)
        expect(Sharding).not_to receive(:select_sandbox_shard)
        instance.send(:archive_ws_sandbox, workspace, { state: Workspace::WORKSPACE_STATE[:archived] })
      end
    end

    context 'when workspace exists in sandbox' do
      it 'handles missing workspace gracefully without errors' do
        stub_sandbox_account
        expect(workspace).not_to receive(:make_current)
        instance.send(:archive_ws_sandbox, workspace, { state: Workspace::WORKSPACE_STATE[:archived] })
      end
    end
  end

  describe 'permissible_domains_for_workspace', account_mode: :msp do
    context 'when workspace has email domain mapping' do
      let(:email_domain) { Faker::Internet.domain_name }
      let(:workspace) { create_client(email_domains: email_domain) }

      it 'should return the allowed domains' do
        expect(workspace.permissible_domains_for_workspace).to eq({allowed_domains: [email_domain]})
      end
    end

    context 'when workspace does not have any email domain mappings' do
      let(:workspace1) { create_client }
      let!(:workspace2) { create_client(email_domains: Faker::Internet.domain_name) }

      it 'should return the restricted domains' do
        expect(workspace1.permissible_domains_for_workspace).to eq({restricted_domains: workspace2.email_domains})
      end
    end
  end

  describe '#update_workspace_settings' do
    let(:workspaces) { double('ActiveRecord::Relation') }

    before do
      allow(Account.current).to receive(:workspaces_from_cache).and_return(workspaces)
    end
    it 'updates workspace settings when workspace count is equal to SINGLE_WORKSPACE_LENGTH' do
      allow(workspaces).to receive(:all_workspaces).and_return([ double('Workspace1'), double('Workspace2') ])
      expect(instance).to receive(:update_workspace_field).with(false)

      instance.send(:update_workspace_settings)
    end

    it 'updates workspace settings when workspace count is equal to MULTI_WORKSPACE_LENGTH' do
      allow(workspaces).to receive(:all_workspaces).and_return([ double('Workspace1'), double('Workspace2'), double('Workspace3') ])
      allow(instance).to receive(:state_previously_changed?).and_return(true)
      allow(instance).to receive(:state_previous_change).and_return([ Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:draft] ])

      expect(instance).to receive(:update_workspace_field).with(true)
      instance.send(:update_workspace_settings)
    end

    it 'does not update workspace settings when state is not changed' do
      allow(workspaces).to receive(:all_workspaces).and_return([ double('Workspace1'), double('Workspace2'), double('Workspace3') ])
      allow(instance).to receive(:state_previously_changed?).and_return(false)
      allow(instance).to receive(:state_previous_change).and_return(nil)
      expect(instance).not_to receive(:update_workspace_field)
      instance.send(:update_workspace_settings)
    end

    it 'does not update workspace settings when workspace count is not equal to SINGLE_WORKSPACE_LENGTH or MULTI_WORKSPACE_LENGTH' do
      allow(workspaces).to receive(:all_workspaces).and_return([ double('Workspace1'), double('Workspace2'), double('Workspace3'), double('Workspace4') ])

      expect(instance).not_to receive(:update_workspace_field)
      instance.send(:update_workspace_settings)
    end
  end

  describe '#update_workspace_field' do
    it 'updates workspace field' do
      expect(instance).to receive(:update_ticket_fields).with(true)
      expect(instance).to receive(:update_change_fields).with(true)
      instance.send(:update_workspace_field, true)
    end
  end

  describe '#update_ticket_fields' do
  it 'updates ticket fields' do
      ticket_field = instance_double('Helpdesk::TicketField', visible_in_portal: false, editable_in_portal: false, required_in_portal: false)
      allow(Account.current.ticket_fields).to receive(:find_by).with(field_type: 'default_workspace').and_return(ticket_field)

      expect(ticket_field).to receive(:visible_in_portal=).with(true)
      expect(ticket_field).to receive(:editable_in_portal=).with(true)
      expect(ticket_field).to receive(:required_in_portal=).with(true)
      expect(ticket_field).to receive(:save)
      expect(Account.current).to receive(:clear_ticket_fields_from_cache)

      instance.send(:update_ticket_fields, true)
    end
end

  describe '#update_change_fields' do
    let(:expected_field_options) do
      {
        'meta' => {
          'visible_in_portal' => true,
          'editable_in_portal' => true,
          'required_in_portal' => true
        }
      }
    end
    it 'updates change fields' do
      change_field = instance_double('Itil::ChangeField')
      allow(Account.current.change_fields).to receive(:find_by).with(field_type: 'default_workspace').and_return(change_field)

      initial_field_options_json = '{"meta":{"visible_in_portal":false,"editable_in_portal":false,"required_in_portal":false}}'
      allow(change_field).to receive(:[]).with(:field_options).and_return(initial_field_options_json)

      expect(change_field).to receive(:field_options=).with(expected_field_options)
      expect(change_field).to receive(:save)
      expect(Account.current).to receive(:clear_change_fields_from_cache)

      instance.send(:update_change_fields, true)
    end

    it 'when field options is not present' do
      change_field = instance_double('Itil::ChangeField')
      allow(Account.current.change_fields).to receive(:find_by).with(field_type: 'default_workspace').and_return(change_field)
      allow(change_field).to receive(:[]).with(:field_options).and_return(nil)
      expect(change_field).to receive(:field_options=).with(expected_field_options)
      expect(change_field).to receive(:save)
      expect(Account.current).to receive(:clear_change_fields_from_cache)
      instance.send(:update_change_fields, true)
    end
  end

  describe '#formatted_current_time' do
    it 'returns formatted current time' do
      expect(instance.send(:formatted_current_time)).to eq(Time.zone.now.strftime('%B %e %l:%M %p %Z'))
    end
  end

  describe '#construct_inline_seed_params' do
    it 'constructs inline seed params' do
      allow(instance).to receive(:display_id).and_return(@current_workspace.display_id)
      allow(instance).to receive(:name).and_return(@current_workspace.name)
      allow(instance).to receive(:template_type).and_return(@current_workspace.template_type)
      allow(instance).to receive(:primary?).and_return(@current_workspace.primary?)
      allow(instance).to receive(:state).and_return(@current_workspace.state)
      allow(instance).to receive(:selected_request_type).and_return(@current_workspace.selected_request_type)

      expected_result = {
        workspace_id: @current_workspace.display_id,
        workspace_name: @current_workspace.name,
        template_type: Workspace::TEMPLATE_TYPE_BY_ID[@current_workspace.template_type],
        primary: @current_workspace.primary?,
        state: @current_workspace.state,
        selected_request_type: @current_workspace.selected_request_type,
        workspace_object: instance
      }

      expect(instance.send(:construct_inline_seed_params)).to eq(expected_result)
    end
  end

  describe '#check_for_requesters' do
    it 'checks for requesters' do
      requesters = [{ requester: instance_double('User', id: 1), user_licenses: 'IT' }]
      allow(instance).to receive(:requester_helper).and_return(requesters)
      expect(instance).to receive(:workspace_requester_to_agent).with(requesters)

      instance.send(:check_for_requesters, { user_licenses: { '1' => 'IT', '2' => 'IT' }, user_ids: [1, 2] })
    end

    it 'checks for requesters when user licenses is blank' do
      expect(instance).not_to receive(:workspace_requester_to_agent)

      instance.send(:check_for_requesters, { user_licenses: nil })
    end
  end

  describe '#fetch_template_type' do
    it 'fetches template type when it is it_like_template?' do
      workspace = instance_double('Workspace', it_like_template?: true)
      expect(instance.send(:fetch_template_type, workspace)).to eq(Workspace::TEMPLATE_TYPE[:it])
    end
    it 'does not fetch template type when it is not it_like_template?' do
      workspace = instance_double('Workspace', it_like_template?: false)
      expect(instance.send(:fetch_template_type, workspace)).to be_nil
    end
  end

  describe '#set_workspace_mode' do
    it 'sets workspace mode' do
      allow(WorkspaceStrategies::Helpers::AccountSignup).to receive(:fetch).with('has_multiple_workspaces?').and_return(true)
      expect(instance).to receive(:update_account_additional_settings).with(false, @account)
      instance.send(:set_workspace_mode)
    end
    it 'sets workspace mode when more than one workspace' do
      allow(WorkspaceStrategies::Helpers::AccountSignup).to receive(:fetch).with('has_multiple_workspaces?').and_return(false)
      expect(instance).to receive(:update_account_additional_settings).with(true, @account)
      instance.send(:set_workspace_mode)
    end
  end

  describe '#enable_single_workspace_mode' do
    it 'enables single workspace mode' do
      allow(@account).to receive(:more_than_one_workspace?).and_return(false)
      expect(instance).to receive(:update_account_additional_settings).with(true)
      expect(SidekiqWorker).to receive(:enqueue).with(SingleWorkspaceMigration, { current_account_id: @account.id, acts_as_tenant: true })
      instance.send(:enable_single_workspace_mode)
    end

    it 'does not enable single workspace mode when more than one workspace' do
      allow(@account).to receive(:more_than_one_workspace?).and_return(true)
      expect(instance).not_to receive(:update_account_additional_settings)
      expect(SidekiqWorker).not_to receive(:enqueue)
      instance.send(:enable_single_workspace_mode)
    end
  end

  describe '#switch_to_multi_workspace' do
    it 'switches to multi workspace' do
      allow(Account.current.workspaces_from_cache).to receive(:length).and_return(3)
      expect_any_instance_of(MultiWorkspaceMigration).to receive(:perform).with({ account_id: Account.current.id })
      expect(Workspace.current).to receive(:make_current)
      instance.send(:switch_to_multi_workspace)
    end
    it 'does not switch to multi workspace when workspace count is not equal to MULTI_WORKSPACE_LENGTH' do
      allow(Account.current.workspaces_from_cache).to receive(:length).and_return(2)
      expect(Workspace.current).not_to receive(:make_current)
      expect_any_instance_of(MultiWorkspaceMigration).not_to receive(:perform)
      instance.send(:switch_to_multi_workspace)
    end
  end

  describe '#update_user_workspace_preferences' do
    let(:display_id) { 123 }
    let(:user) { instance_double('User') }
    let(:workspaces) { [] }

    before do
      allow(instance).to receive(:current_user).and_return(user)
      allow(user).to receive(:user_workspaces_exclude_global).with(:view_admin).and_return(workspaces)
      allow(user).to receive(:preferences).and_return({})
      allow(user).to receive(:merge_preferences=)
      allow(user).to receive(:update)
    end

    context 'when user does not have exactly 2 workspaces (excluding global)' do
      it 'updates preferences with display_id without preserving old workspace preferences' do
        workspaces = [double('Workspace1')]
        allow(user).to receive(:user_workspaces_exclude_global).with(:view_admin).and_return(workspaces)
        expected_preferences = {
          workspace: {
            isNewWSPopupShown: display_id,
            isDraftWSModalShown: false
          }
        }
        expect(user).to receive(:merge_preferences=).with(expected_preferences)
        expect(user).to receive(:update).with({ preferences: user.preferences })
        instance.send(:update_user_workspace_preferences, display_id)
      end
    end

    context 'when user has exactly 2 workspaces (excluding global)' do
      let(:workspaces) { [double('Workspace1'), double('Workspace2')] }

      context 'when old preferences exist' do
        it 'preserves isPrimaryWSPopupShown and isGlobalSettingsBtnPopupShown from old preferences' do
          old_preferences = {
            workspace: {
              isPrimaryWSPopupShown: true,
              isGlobalSettingsBtnPopupShown: false
            }
          }
          allow(user).to receive(:preferences).and_return(old_preferences)
          expected_preferences = {
            workspace: {
              isNewWSPopupShown: display_id,
              isDraftWSModalShown: false,
              isPrimaryWSPopupShown: true,
              isGlobalSettingsBtnPopupShown: false
            }
          }
          expect(user).to receive(:merge_preferences=).with(expected_preferences)
          expect(user).to receive(:update).with({ preferences: user.preferences })
          instance.send(:update_user_workspace_preferences, display_id)
        end
      end

      context 'when old preferences are missing or nil' do
        it 'sets isPrimaryWSPopupShown and isGlobalSettingsBtnPopupShown to false' do
          old_preferences = { workspace: { isPrimaryWSPopupShown: nil, isGlobalSettingsBtnPopupShown: nil } }
          allow(user).to receive(:preferences).and_return(old_preferences)
          expected_preferences = {
            workspace: {
              isNewWSPopupShown: display_id,
              isDraftWSModalShown: false,
              isPrimaryWSPopupShown: false,
              isGlobalSettingsBtnPopupShown: false
            }
          }
          expect(user).to receive(:merge_preferences=).with(expected_preferences)
          expect(user).to receive(:update).with({ preferences: user.preferences })
          instance.send(:update_user_workspace_preferences, display_id)
        end
      end
    end
  end

  describe '#update_account_additional_settings' do
    it 'updates account additional settings' do
      allow(@account.account_additional_settings_from_cache).to receive(:additional_settings).and_return({})
      expect(@account.account_additional_settings).to receive(:update).with(additional_settings: { single_workspace_mode: true })

      instance.send(:update_account_additional_settings, true, @account)
    end
  end

  describe '#populate_workspace_privilege' do
    it 'populates workspace privilege' do
      allow(instance).to receive(:template_type).and_return(@current_workspace.template_type)

      expect(instance).to receive(:assign_data_role).with(User.current, @current_workspace.template_type)

      instance.send(:populate_workspace_privilege)
    end
  end

  describe '#update_onboarding_progress' do
    it 'updates onboarding progress' do
      allow(Config).to receive(:onboarding_progress_ws_config).with(@current_workspace).and_return({})
      expect(Config).to receive(:onboarding_progress_ws=).with({ create_workspace: true, workspace: @current_workspace })
      instance.send(:update_onboarding_progress)
    end
  end

  describe '#assign_data_role' do
    it 'assigns data role' do
      workspace_privilege = instance_double('WorkspacePrivilege')
      workspace_privileges_association = instance_double('ActiveRecord::Associations::CollectionProxy')
      user = instance_double('User', id: 1, workspace_privileges: workspace_privileges_association)
      allow(instance).to receive(:display_id).and_return(@current_workspace.display_id)
      allow(User).to receive(:current).and_return(user)
      allow(workspace_privileges_association).to receive(:find_or_initialize_by).with(workspace_id: @current_workspace.display_id).and_return(workspace_privilege)

      expect(workspace_privilege).to receive(:assign_workspace_data_role).with(@current_workspace.display_id, user, @current_workspace.template_type)
      expect(workspace_privilege).to receive(:assign_feature_based_roles).with(@current_workspace.display_id, user)
      expect(workspace_privilege).to receive(:user_id=).with(user.id)
      expect(workspace_privilege).to receive(:save)

      instance.send(:assign_data_role, User.current, @current_workspace.template_type)
    end
  end

  describe '#ws_options' do
    it 'returns ws options' do
      mail_config = { user_key: 'user_email' }
      send_to_user = 'user@example.com'
      expect(instance.send(:ws_options, mail_config, send_to_user)).to eq({ 'user_email' => 'user@example.com' })
    end
  end

  describe '#deliver_ws_notification' do
    let(:workspace) { instance_double('Workspace') }
    let(:performed_agent) { instance_double('User') }
    let(:send_to_user) { 'user@example.com' }
    let(:portal) { instance_double('Portal') }
    let(:mail_config) { { template: 'template', subj_template: 'subject', user_key: 'email', email_config: nil } }
    let(:primary_email_config) { instance_double('EmailConfig') }
    let(:expected_params) do
      {
        email_body: 'Email Body',
        subject: 'Rendered Subject',
        reply_email: 'support@freshservice.com'
      }
    end

    before do
      allow(Portal).to receive(:current).and_return(portal)
      allow(workspace).to receive(:mail_configs).and_return(mail_config)
      allow(workspace).to receive(:subject_content).and_return('Subject Template')
      allow(instance).to receive(:ws_options).and_return({ 'email' => send_to_user })
      allow(instance).to receive(:render_email_template).and_return('Email Body', 'Rendered Subject')
      allow(instance).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:primary_email_config).and_return(primary_email_config)
      stub_const('Helpdesk::EMAIL', { from: 'support@freshservice.com' })
    end

    it 'delivers notification via UserNotifier' do
      expect(UserNotifier).to receive(:send_with_sidekiq).with(:user_activation, send_to_user, expected_params, primary_email_config, :user_activation)

      instance.send(:deliver_ws_notification, :user_activation, workspace, performed_agent, send_to_user)
    end

    context 'when mail_config includes email_config' do
      it 'uses email_config from mail_config' do
        email_config = instance_double('EmailConfig')
        mail_config_with_email = mail_config.merge(email_config: email_config)
        allow(workspace).to receive(:mail_configs).and_return(mail_config_with_email)
        expect(UserNotifier).to receive(:send_with_sidekiq).with(:user_activation, send_to_user, expected_params, email_config, :user_activation)

        instance.send(:deliver_ws_notification, :user_activation, workspace, performed_agent, send_to_user, email_config)
      end
    end

    context 'when Portal.current is nil' do
      it 'uses main_portal_from_cache' do
        main_portal = instance_double('Portal')
        allow(Portal).to receive(:current).and_return(nil)
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:main_portal_from_cache).and_return(main_portal)
        expect(workspace).to receive(:mail_configs).with(main_portal, EmailHelper::MAIL_TYPES['user_activation'], nil, false, {}, send_to_user)

        instance.send(:deliver_ws_notification, :user_activation, workspace, performed_agent, send_to_user)
      end
    end

    context 'when mail_config not includes email_config' do
      it 'uses primary_email_config from account' do
        allow(workspace).to receive(:mail_configs).and_return(mail_config)
        expect(UserNotifier).to receive(:send_with_sidekiq).with(:user_activation, send_to_user, expected_params, primary_email_config, :user_activation)

        instance.send(:deliver_ws_notification, :user_activation, workspace, performed_agent, send_to_user)
      end
    end
  end

  describe '#users_to_notify' do
    before do
      allow(instance).to receive(:display_id).and_return(@current_workspace.display_id)
    end

    context 'when mail_type is workspace_created' do
      it 'returns admin_task_agents and workspace leaders' do
        admin_agent = instance_double('User')
        allow(Account.current).to receive(:admin_task_agents).and_return([admin_agent])
        allow(@current_workspace).to receive(:leaders).and_return([])

        result = instance.send(:users_to_notify, :workspace_created, @current_workspace)
        expect(result).to contain_exactly(admin_agent)
      end
    end

    context 'when mail_type is not workspace_created' do
      it 'returns admin_task_agents, workspace leaders, and workspace admins for current workspace' do
        admin_agent = instance_double('User')
        workspace_admin = instance_double('User')
        allow(Account.current).to receive(:admin_task_agents).and_return([admin_agent])
        allow(@current_workspace).to receive(:leaders).and_return([])
        allow(Account.current).to receive(:workspace_admins).with([@current_workspace.display_id]).and_return([workspace_admin])

        result = instance.send(:users_to_notify, :workspace_updated, @current_workspace)

        expect(result).to contain_exactly(admin_agent, workspace_admin)
      end
    end
  end

  describe '#associate_workspace_admins' do
    let(:workspace) { instance_double('Workspace') }
    let(:user) { instance_double('User', id: 1) }
    let(:params) { { user_ids: [2, 3]} }

    before do
      allow(User).to receive(:current).and_return(user)
      allow(instance).to receive(:check_for_requesters).with(params)
      allow(instance).to receive(:fetch_template_type).with(workspace).and_return(Workspace::TEMPLATE_TYPE[:it])
    end

    it 'associates workspace admins' do
      allow(workspace).to receive(:add_agent).with([user.id], false, Workspace::TEMPLATE_TYPE[:it], false, params)
      allow(workspace).to receive(:add_agent).with([2, 3], true, Workspace::TEMPLATE_TYPE[:it], false, params)

      instance.send(:associate_workspace_admins, workspace, params)

      expect(workspace).to have_received(:add_agent).with([user.id], false, Workspace::TEMPLATE_TYPE[:it], false, params)
      expect(workspace).to have_received(:add_agent).with([2, 3], true, Workspace::TEMPLATE_TYPE[:it], false, params)
    end

    it 'when action is create' do
      params = { user_ids: [2, 3], action: 'create' }.with_indifferent_access
      allow(instance).to receive(:check_for_requesters).with(params)
      allow(workspace).to receive(:add_agent)
      instance.send(:associate_workspace_admins, workspace, params)

      expect(workspace).not_to have_received(:add_agent).with([1], false, Workspace::TEMPLATE_TYPE[:it], false, params)
      expect(workspace).to have_received(:add_agent).once
      expect(workspace).to have_received(:add_agent).with(match_array([1, 2, 3]), true, Workspace::TEMPLATE_TYPE[:it], false, params)
    end
  end

  describe '#manage_workspace_notification_preferences' do
    let(:workspace) { instance_double('Workspace', display_id: 1) }

    it 'manages workspace notification preferences when override_flag is true' do
      allow(workspace).to receive(:update_preferences).with(:ws_specific_email_notifications, true)
      allow(instance).to receive(:clone_global_notifications).with(workspace)
      instance.send(:manage_workspace_notification_preferences, workspace, true)

      expect(workspace).to have_received(:update_preferences).with(:ws_specific_email_notifications, true)
      expect(instance).to have_received(:clone_global_notifications).with(workspace)
    end

    it 'manages workspace notification preferences when override_flag is false' do
      email_notifications = [instance_double('Itil::EmailNotification')]
      allow(workspace).to receive(:update_preferences).with(:ws_specific_email_notifications, false)
      allow(Itil::EmailNotification).to receive(:where).with(workspace_id: workspace.display_id).and_return(email_notifications)
      allow(email_notifications).to receive(:destroy_all)
      instance.send(:manage_workspace_notification_preferences, workspace, false)

      expect(workspace).to have_received(:update_preferences).with(:ws_specific_email_notifications, false)
      expect(email_notifications).to have_received(:destroy_all)
    end
  end

  describe '#category_name' do
    let(:workspace) { instance_double('Workspace') }
    it 'returns category name when it is it_like_template?' do
      allow(instance).to receive(:it_like_template?).and_return(true)
      expect(instance.send(:category_name)).to eq('it')
    end

    it 'returns category name when it is not it_like_template?' do
      allow(instance).to receive(:it_like_template?).and_return(false)
      expect(instance.send(:category_name)).to eq('business')
    end
  end

  describe '#clone_global_notifications' do
    let(:workspace) { instance_double('Workspace', display_id: 123) }
    let(:dynamic_template) { instance_double('DynamicNotificationTemplate') }
    let(:email_agent) { instance_double('EmailNotificationAgent') }
    let(:global_notification) do
      instance_double('Itil::EmailNotification',
        dynamic_notification_templates: [dynamic_template],
        email_notification_agents: [email_agent]
      )
    end
    let(:cloned_notification) { instance_double('Itil::EmailNotification') }
    let(:cloned_template) { instance_double('DynamicNotificationTemplate') }
    let(:cloned_agent) { instance_double('EmailNotificationAgent') }
    let(:query_chain) { double('ActiveRecord::Relation') }

    before do
      allow(Itil::EmailNotification).to receive(:overridable_ws_notifications).and_return(query_chain)
      allow(query_chain).to receive(:includes).and_return(query_chain)
      allow(query_chain).to receive(:where).and_return(query_chain)
      allow(query_chain).to receive(:find_each).and_yield(global_notification)

      allow(global_notification).to receive(:dup).and_return(cloned_notification)
      allow(dynamic_template).to receive(:dup).and_return(cloned_template)
      allow(email_agent).to receive(:dup).and_return(cloned_agent)
      allow(cloned_notification).to receive(:assign_attributes)
      allow(cloned_notification).to receive(:save!)
    end

    it 'clones global notifications with all associations' do
      instance.send(:clone_global_notifications, workspace)

      expect(global_notification).to have_received(:dup)
      expect(cloned_notification).to have_received(:assign_attributes).with(
        workspace_id: workspace.display_id,
        dynamic_notification_templates: [cloned_template],
        email_notification_agents: [cloned_agent]
      )
      expect(cloned_notification).to have_received(:save!)
    end
  end

  describe '#render_email_template' do
    let(:workspace) { create_workspace({}) }
    let(:template) { 'Hello {{workspace_name}}' }
    let(:options) { { 'workspace_name' => workspace.name } }
    let(:performed_agent) { @agent }

    before do
      @account.make_current
      allow(instance).to receive(:current_account).and_return(@account)
    end

    context 'when workspace name ends with display_id' do
      before do
        workspace.update(name: "#{workspace.name}_#{workspace.display_id}")
      end

      it 'removes the display_id suffix from workspace name' do
        original_name = workspace.name
        result = instance.send(:render_email_template, workspace, template, options, performed_agent)
        expect(workspace.name).to eq(original_name)
        expect(result).to include(workspace.name.gsub(/_#{workspace.display_id}$/, ''))
      end
    end

    context 'when workspace name does not end with display_id' do
      it 'does not modify workspace name' do
        original_name = workspace.name
        instance.send(:render_email_template, workspace, template, options, performed_agent)
        expect(workspace.name).to eq(original_name)
      end
    end
  end
end
