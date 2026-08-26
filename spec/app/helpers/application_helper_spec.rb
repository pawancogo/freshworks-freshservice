# frozen_string_literal: false
require 'spec_helper'
RSpec.describe ApplicationHelper, type: :helper do
  let(:account) { @account.make_current }
  include UsersHelper
  include RolesHelper
  include Ticket::TicketsHelper
  include TicketHelper
  include DepartmentsTestHelper
  include ModernUiHelper

  def feature?(sym)
    Account.current.features_included?(sym)
  end

  def allowed_in_portal?(feature)
    feature?(feature)
  end

  def privilege?(priv)
    User.current.privilege?(priv)
  end

  before(:each) do
    @account.make_current
    allow(Account).to receive(:current).and_return(account)
  end

  context 'when ITIL Feature is not present' do
    it 'should return placeholders without problem fields' do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(false)
      pc_object = itil_ticket_placeholders
      expect(pc_object[:problem_fields]).to be(nil)
    end
    it 'includes nested placeholders for planned start and end dates when workflow_module is true and workload_management is enabled' do
      allow(Account.current).to receive(:workload_management_enabled?).and_return(true)
      allow(Account.current).to receive(:is_sandbox?).and_return(false)
      placeholders = ticket_placeholders(true)
      planned_nested_vals = [
        [['{{ticket.planned_start_date_iso}}', "#{I18n.t('ticket.planned_start_date')} ISO", '', 'planned_start_date_iso', { field_type: 'text' }]],
        [['{{ticket.planned_end_date_iso}}', "#{I18n.t('ticket.planned_end_date')} ISO", '', 'planned_end_date_iso', { field_type: 'text' }]]
      ]
      expect(placeholders[:ticket_fields]).to include(
        ['{{ticket.planned_start_date}}', I18n.t('ticket.planned_start_date'), '', 'ticket_planned_start_date', { nested: planned_nested_vals[0], field_type: 'text' }]
      )
      expect(placeholders[:ticket_fields]).to include(
        ['{{ticket.planned_end_date}}', I18n.t('ticket.planned_end_date'), '', 'ticket_planned_end_date', { nested: planned_nested_vals[1], field_type: 'text' }]
      )
    end

    it 'includes field_type in ticket placeholders' do
      allow(helper).to receive(:email_notifications_obj).and_return(nil)
      allow(helper).to receive(:msp_enabled?).and_return(false)
      allow(helper).to receive(:current_account).and_return(@account)
      placeholders = helper.ticket_placeholders
      expect(placeholders[:tickets].first[4]).to eq({ field_type: 'text' })
      expect(placeholders[:tickets].find { |p| p[0] == '{{ticket.description}}' }[4]).to eq({ field_type: 'paragraph' })
      expect(placeholders[:ticket_fields].first[4]).to eq({ field_type: 'text' })
    end
  end

  context 'Primary Alert Placeholders' do
    it 'should return date time message for placeholders in alert when er timezone message is enabled' do
      allow(Account.current).to receive(:er_timezone_message?).and_return(true)
      placeholders = {}
      result = primary_alert_placeholders(placeholders)
      expect(result[11][3]).to eq('created_at')
      expect(result[11][2]).to eq("Date fields will work based on your account's time zone")
      expect(result[12][3]).to eq('occurrence_time')
      expect(result[12][2]).to eq("Date fields will work based on your account's time zone")
    end

    it 'should return date time message for placeholders in alert when er timezone message is disabled' do
      allow(Account.current).to receive(:er_timezone_message?).and_return(false)
      placeholders = {}
      result = primary_alert_placeholders(placeholders)
      expect(result[11][3]).to eq('created_at')
      expect(result[11][2]).to eq('')
      expect(result[12][3]).to eq('occurrence_time')
      expect(result[12][2]).to eq('')
    end

    it 'should include field_type in alert placeholders' do
      placeholders = {}
      result = primary_alert_placeholders(placeholders)
      expect(result[0][4]).to eq({ field_type: 'text' })
      expect(result[9][4]).to eq({ field_type: 'paragraph' })
    end
  end

  context 'when notification type is PIR Approval' do
    it 'should exclude service_catalog and requested_for keys' do
      email_notification_obj = double('email_notification_obj')
      allow(email_notification_obj).to receive(:token).and_return(:pir_approval)
      allow(helper).to receive(:email_notifications_obj).and_return(email_notification_obj)
      allow(helper).to receive(:msp_enabled?).and_return(false)
      allow(helper).to receive(:current_account).and_return(@account)

      placeholders = helper.ticket_placeholders
      expect(placeholders.key?(:service_catalog)).to be(false)
      expect(placeholders.key?(:requested_for)).to be(false)
      expect(placeholders.key?(:tickets)).to be(true)
      expect(placeholders.key?(:helpdesk)).to be(true)
      expect(placeholders.key?(:ticket_fields)).to be(true)
    end
  end

  context 'when MSP feature is enabled', account_mode: :msp do

    let(:placeholders) { ticket_placeholders }

    it 'should return contact placeholders' do
      requester_placeholders = placeholders[:contact]
      expect(requester_placeholders).not_to be(nil)
      contact_pl = ['{{ticket.contact.name}}', CustomTranslate.by_strategy('contact_name'), '', 'ticket_requester_name', {field_type: 'text'}]
      expect(requester_placeholders.include?(contact_pl)).to be(true)
    end

    context 'when service catalog feature is not present' do
      before do
        Account.current.features.service_catalog.destroy
      end

      it 'should not return requeted_for placeholders' do
        expect(ticket_placeholders.key?(:requested_for)).to be(false)
      end
    end

    context 'when service catalog feature is present' do
      it 'should return requeted_for placeholders' do
        expect(ticket_placeholders.key?(:requested_for)).to be(true)
      end
    end

    it 'should return placeholders with client fields' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      expect(placeholders[:client_fields].any? { |p| p[0] == '{{ticket.client.name}}' }).to be(true)
    end

    it 'should return placeholders with contact and client_fields as key' do
      expect(placeholders.key?(:contact)).to be(true)
      expect(placeholders.key?(:client_fields)).to be(true)
    end
  end
  context 'react page helpers' do
    it 'should pjax to react home' do
      exp = 'react home'
      msg = pjax_link_to('react home', '/b/', {}, nil, true)
      expect(msg).to match(/#{exp}/)
    end
  end

  context 'when ams enabled workspaces is called' do
    let(:workspace1) { Account.current.workspaces.create(display_id: 1) }
    let(:workspace2) { Account.current.workspaces.create(display_id: 2) }
    let(:workspaces) { [workspace1, workspace2] }

    before do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    end

    it 'should return ams enabled workspace ids if alert management feature is enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:alert_management).and_return(true)
      allow(::Config).to receive(:alert_management).and_return(true)
      mock_relation = double('ActiveRecord_Relation', order: workspaces)
      allow(Workspace).to receive(:visible).and_return(mock_relation)
      expect(ams_enabled_workspaces).to eq([workspace1.display_id, workspace2.display_id])
    end

    it 'should not return ams enabled workspace ids if alert management feature is disabled' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:alert_management).and_return(false)
      expect(ams_enabled_workspaces).to eq([])
    end
  end

  describe '#get_account_attributes' do
    context 'account mode verify' do
      before do
        user = add_test_agent(@account)
        user.make_current
        allow(helper).to receive(:current_account).and_return(@account)
        allow(helper).to receive(:current_user).and_return(user)
      end
      it 'with itsm mode, should return itsm' do
        account_attr = JSON.parse(helper.get_account_attributes)
        expect(account_attr['mode']).to eq('itsm')
      end
      it 'with msp mode, should return msp' do
        @account.update(mode: 'msp')
        account_attr = JSON.parse(helper.get_account_attributes)
        expect(account_attr['mode']).to eq('msp')
      end
    end
  end

  context 'when user has various privileges and workspace configurations' do
    let(:current_user) { add_new_user(Account.current) }
    before(:each) do
      allow(helper).to receive(:current_account).and_return(@account)
      allow(helper).to receive(:current_user).and_return(current_user)
    end
    [
      {
        has_playgod_privilege: true,
        has_view_admin_privilege: false,
        single_workspace_mode: true,
        global_settings_visibility: false,
        expected_result: true
      },
      {
        has_view_admin_privilege: true,
        single_workspace_mode: false,
        global_settings_visibility: false,
        expected_result: false
      },
      {
        has_view_admin_privilege: true,
        workspace_count:2,
        single_workspace_mode: true,
        global_settings_visibility: false,
        expected_result: true
      },
      {
        has_view_admin_privilege: false,
        single_workspace_mode: true,
        global_settings_visibility: true,
        expected_result: false
      },
      {
        has_view_admin_privilege: false,
        single_workspace_mode: false,
        global_settings_visibility: false,
        expected_result: false
      }
    ].each do |test_case|
      it "returns #{test_case[:expected_result]} for manage_ws_privilege: #{test_case[:has_manage_ws_privilege]}, view_admin_privilege: #{test_case[:has_view_admin_privilege]}, single_workspace_mode: #{test_case[:single_workspace_mode]}" do
        allow(current_user).to receive(:privilege?).with(:admin_tasks, nil, { options: { account_level_access: true } }).and_return(test_case[:has_playgod_privilege].to_s.to_bool)
        allow(current_user).to receive(:privilege?).with(:view_admin).and_return(test_case[:has_view_admin_privilege])
        allow(current_user).to receive(:user_workspaces_exclude_global).with(:view_admin).and_return(
          Array.new(test_case.fetch(:workspace_count, 0), 'workspace1')
        )

        allow(Workspace).to receive(:single_workspace_mode).and_return(test_case[:single_workspace_mode])
        allow_any_instance_of(ApplicationHelper).to receive(:global_settings_visible?).and_return(test_case[:global_settings_visibility])
        expect(helper.can_access_workspace).to eq(test_case[:expected_result])
      end
    end
  end

  context 'when the user is not a business team addon agent' do
    let(:current_user) { add_new_user(Account.current) }
    let(:workspace1_id) { rand(1..1000) }
    let(:workspace2_id) { rand(1..1000) }
    let(:privileged_workspaces_cache) { { view_contact: [workspace1_id], view_department: [workspace2_id] } }

    before do
      # Shared mock setup
      allow(helper).to receive(:current_user).and_return(current_user)
      allow(current_user).to receive(:business_team_addon_agent?).and_return(false)
      allow(Helpdesk::Roles).to receive(:WORKSPACE_SCOPE_ACCOUNT_LEVEL_ELEVATED_PERMISSION).and_return([:view_contact, :view_department])
    end

    context 'when the user has workspace with elevated permissions' do
      before do
        allow(current_user).to receive(:privileged_workspace_from_cache).and_return(privileged_workspaces_cache)
        allow(current_user).to receive(:privilege?).with(:view_admin, nil, options: { account_level_access: true }).and_return(false)
        allow(current_user).to receive(:privilege?).with(:admin_tasks).and_return(false)
      end

      it 'returns true if user has elevated workspace permissions' do
        expect(global_settings_visible?).to be(true)
      end
    end

    context 'when the user does not have workspace with elevated permissions' do
      before(:each) do
        allow(current_user).to receive(:privileged_workspace_from_cache).and_return({})
        allow(current_user).to receive(:privilege?).with(:admin_tasks).and_return(false)
        allow(current_user).to receive(:privilege?).with(:view_admin, nil, options: { account_level_access: true }).and_return(false)
      end

      context 'when the user has view_admin privilege' do
        before do
          allow(current_user).to receive(:privilege?).with(:view_admin, nil, options: { account_level_access: true }).and_return(true)
        end

        it 'returns true if user has view_admin privilege' do
          expect(global_settings_visible?).to be(true)
        end
      end

      context 'when the user has admin_tasks privilege' do
        before do
          allow(current_user).to receive(:privilege?).with(:admin_tasks).and_return(true)
        end

        it 'returns true if user has admin_tasks privilege' do
          expect(global_settings_visible?).to be(true)
        end
      end
    end
    context 'when the one drive is installed in app' do
      before do
        allow(helper).to receive(:current_account).and_return(@account)
      end
      it 'should not return onedrive for support portal cloud apps' do
        allow(helper).to receive(:installed_apps).and_return({one_drive: 'this is one drive app'})
        expect(helper.cloud_files_installed_for_support?).to be_nil
      end
      it 'should not return onedrive for support portal cloud apps' do
        allow(helper).to receive(:installed_apps).and_return({box: 'this is box drive app'})
        expect(helper.cloud_files_installed_for_support?).to eq([:box])
      end
      it 'should return all the cloud apps' do
        allow(helper).to receive(:installed_apps).and_return({one_drive: 'this is one drive app', dropbox: 'this is one drive app', box: 'this is one drive app', google_drive: 'this is one drive app'})
        expect(helper.cloud_files_installed?).to eq([:one_drive, :dropbox, :box, :google_drive])
      end
      it 'should only return cloud apps with onedrive' do
        allow(helper).to receive(:installed_apps).and_return({one_drive: 'this is one drive app', dropbox: 'this is one drive app', box: 'this is one drive app', google_drive: 'this is one drive app'})
        expect(helper.cloud_files_installed_for_support?).to eq([:dropbox, :box, :google_drive])
      end
    end
  end

  describe '#appcues_people_tracing' do
    let(:current_user) { add_new_user(Account.current) }
    let(:subscription) { instance_double('Subscription', subscription_plan: instance_double('Plan', name: 'Enterprise'), active?: subscription_active) }
    let(:subscription_active) { false }
    before(:each) do
      allow(helper).to receive(:current_account).and_return(@account)
      allow(helper).to receive(:current_user).and_return(current_user)
      allow(Subscription).to receive(:fetch_by_account_id).with(account.id).and_return(subscription)
      allow(@account).to receive(:subscription_from_cache).and_return(subscription)
      allow(helper).to receive(:show_recommended_for_you?).and_return(false)
      allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('pod1')
    end
    context 'when account id is odd and show_recommended_for_you? is false' do
      it 'returns the correct appcues attributes with iswscreator as false and no isCopilotEnabled or userLanguage when subscription is inactive' do
        expected_attributes = {
          accountMode: 'itsm',
          userId: current_user.id,
          name: current_user.name,
          plan: 'Enterprise',
          roles: ['Agent'],
          pod: 'pod1',
          isrecommendedlauncher: false,
          iswscreator: nil
        }
        expect(helper.appcues_people_tracing).to eq(expected_attributes)
      end
    end
    context 'when user preferences include isNewWSPopupShown' do
      let(:current_user) do
        instance_double(
          'User',
          id: 123,
          name: 'Test User',
          get_user_roles: ['Agent'],
          preferences: { workspace: { isNewWSPopupShown: true } },
          language: 'en'
        )
      end
      let(:subscription_active) { true }
      before { allow(@account).to receive(:copilot_enabled_users).and_return([]) }
      it 'sets iswscreator to true, isCopilotEnabled to false and userLanguage when user is not in copilot_enabled_users' do
        expected_attributes = {
          accountMode: 'itsm',
          userId: current_user.id,
          name: current_user.name,
          plan: 'Enterprise',
          roles: ['Agent'],
          pod: 'pod1',
          isrecommendedlauncher: false,
          iswscreator: true,
          isCopilotEnabled: false,
          userLanguage: 'en'
        }
        expect(helper.appcues_people_tracing).to eq(expected_attributes)
      end
    end
    context 'when subscription is not active' do
      let(:subscription_active) { false }
      it 'does not include isCopilotEnabled or userLanguage in the returned attributes' do
        result = helper.appcues_people_tracing
        expect(result).not_to have_key(:isCopilotEnabled)
        expect(result).not_to have_key(:userLanguage)
      end
    end

    context 'when subscription is active and user is in copilot_enabled_users' do
      let(:subscription_active) { true }
      before { allow(@account).to receive(:copilot_enabled_users).and_return([current_user.id]) }
      it 'includes isCopilotEnabled as true and userLanguage from current_user' do
        allow(current_user).to receive(:language).and_return('fr')
        result = helper.appcues_people_tracing
        expect(result[:isCopilotEnabled]).to eq(true)
        expect(result[:userLanguage]).to eq('fr')
      end
    end
  end

  describe '#inline_manual_dynamic_options' do
    before do
      allow(helper).to receive(:current_account).and_return(@account)
      allow(@account).to receive_message_chain(:itil_changes, :first).and_return(nil)
      allow(@account).to receive_message_chain(:workflows, :first).and_return(nil)
    end

    it 'returns the correct inline manual options when ticket is present' do
      expected_options = {
        variables: {
          'tickets': @account.tickets.first.display_id,
          'changes': nil,
          'automators': nil
        }
      }
      expect(helper.inline_manual_dynamic_options).to eq(expected_options)
    end

    it 'returns the correct inline manual options when ticket is not present' do
      allow(@account).to receive_message_chain(:tickets, :use_index, :first).and_return(nil)
      expected_options = {
        variables: {
          'tickets': nil,
          'changes': nil,
          'automators': nil
        }
      }
      expect(helper.inline_manual_dynamic_options).to eq(expected_options)
    end
  end

  describe '#sandbox_prod_header_message' do
    let(:request) { double('Request', path: '/admin/automators') }

    before do
      allow(helper).to receive(:current_account).and_return(@account)
      allow(helper).to receive(:request).and_return(request)
      allow(@account).to receive(:instance_management_enabled?).and_return(true)
      allow(@account).to receive(:cloned_account?).and_return(true)
      allow(@account).to receive(:get_sandbox_full_url).and_return('https://sandbox.freshservice-dev.com')
    end

    context 'when instance management is enabled and account is cloned' do
      it 'returns the correct message for admin automators path' do
        expect(helper.sandbox_prod_header_message).to eq("<div class='prod-sandbox-notice text-center hide'><p>This module supports data sync between Sandboxes and Production, except for Software Users workflows. Exercise caution when syncing changes to Production.</p></div>")
      end

      it 'returns the correct message for other paths' do
        allow(request).to receive(:path).and_return('/some/other/path')
        expect(helper.sandbox_prod_header_message).to eq("<div class='prod-sandbox-notice text-center hide'><p>This module supports data sync between Sandboxes and Production. Exercise caution when syncing changes to Production.</p></div>")
      end
    end
  end

  describe '#construct_itil_field_element' do
    let(:form_builder) { double('FormBuilder') }
    let(:object_name) { :template_data }
    let(:field_label) { 'Change Date' }
    let(:required) { true }
    let(:field_value) { Time.zone.parse('2024-01-01') }
    let(:field_name) { 'change_date' }
    let(:in_portal) { true }
    let(:is_edit) { false }
    let(:obj) { double('Item', new_record?: false) }
    let(:builder) { double('Builder') }

    before do
      allow(helper).to receive(:current_account).and_return(@account)
      allow(helper).to receive(:request).and_return(request)
      allow(helper).to receive(:params).and_return(action: 'new')
    end

    context 'when field is a change field, dom_type is date, and in_portal is true' do
      it 'constructs the label with _date' do
        dom_type = 'date'
        field = Itil::ChangeField.new(name: 'change_field', field_type: 'custom_date', label: 'change_field')
        allow(field).to receive(:translated_label).and_return('test')
        label = helper.construct_itil_field_element(form_builder, object_name, field, field_label, dom_type, required, field_value, field_name, in_portal, is_edit, obj)
        expect(label).to include("#{field.field_name}_date")
      end
    end
    context 'when field is not a change field, dom_type is date, and in_portal is true' do
      it 'does not construct label with _date' do
        dom_type = 'date'
        field = Itil::ProblemField.new(name: 'problem_field', field_type: 'custom_date', label: 'change_field')
        allow(field).to receive(:translated_label).and_return('test')
        label = helper.construct_itil_field_element(form_builder, object_name, field, field_label, dom_type, required, field_value, field_name, in_portal, is_edit, obj)
        expect(label).to_not include("#{field.field_name}_date")
      end
    end

    context 'when field is not a change field, dom_type is html_paragraph, and in_portal is true' do
      it 'does not construct label with _date' do
        dom_type = 'html_paragraph'
        mod = obj.class.name.split('::').second.downcase
        body_instance = double("#{mod}_body")
        allow(obj).to receive("#{mod}_body").and_return(body_instance)
        allow(form_builder).to receive(:fields_for).with("#{mod}_body".to_sym, body_instance).and_yield(builder)
        allow(builder).to receive(:text_area).and_return('<textarea>mocked_textarea</textarea>')
        field = Itil::ChangeField.new(name: 'change_field', field_type: 'custom_date', label: 'change_field')
        allow(field).to receive(:translated_label).and_return('test')
        label = helper.construct_itil_field_element(form_builder, object_name, field, field_label, dom_type, required, field_value, field_name, in_portal, is_edit, obj)
        expect(label).to include("#{"label_for_##{object_name}"}")
      end
    end

    context 'when field_type is default_workspace and in_portal is true' do
      let(:ws_choices) { [['IT Workspace', 1, {}]] }

      it 'calls Workspace.dropdown_choices_for_portal with restrict_to_portal: true' do
        dom_type = 'dropdown'
        field = Itil::ChangeField.new(name: 'workspace_id', field_type: 'default_workspace', label: 'Workspace')
        allow(field).to receive(:translated_label).and_return('Workspace')
        allow(Workspace).to receive(:dropdown_choices_for_portal).with(obj, restrict_to_portal: true).and_return(ws_choices)

        result = helper.construct_itil_field_element(form_builder, object_name, field, field_label, dom_type, required, '', 'workspace_id', true, is_edit, obj)
        expect(result).to include('select')
      end
    end

    context 'when field_type is default_workspace and in_portal is false' do
      let(:ws_choices) { [['All Workspaces', 1, {}]] }

      it 'calls field.html_unescaped_choices' do
        dom_type = 'dropdown'
        field = Itil::ChangeField.new(name: 'workspace_id', field_type: 'default_workspace', label: 'Workspace')
        allow(field).to receive(:translated_label).and_return('Workspace')
        allow(field).to receive(:html_unescaped_choices).with(obj).and_return(ws_choices)

        result = helper.construct_itil_field_element(form_builder, object_name, field, field_label, dom_type, required, '', 'workspace_id', false, is_edit, obj)
        expect(result).to include('select')
      end
    end
  end

  describe 'ticket field element helpers' do
    let(:ticket) { create_ticket }
    let(:form_builder) { ActionView::Helpers::FormBuilder.new('ticket', ticket, helper, {}) }
    let(:paragraph_field_with_closure) { create_custom_field_ticket('cf_para', :paragraph, required: false, required_for_closure: true, section: true) }
    let(:text_field) { create_custom_field_ticket('cf_txt', :text) }
    let(:content_field) { create_custom_content_field }

    before do
      helper.instance_variable_set(:@ticket, ticket)
      helper.instance_variable_set(:@item, ticket)
      allow(helper).to receive(:current_account).and_return(@account)
    end

    it 'adds required_closure and section_field classes when applicable' do
      cls = helper.send(:build_ticket_element_class, true, 'text', paragraph_field_with_closure, 'ticket')
      expect(cls).to include('required_closure')
      expect(cls).to include('section_field')
    end

    it 'determines ticket field name when blank or present' do
      expect(helper.send(:determine_ticket_field_name, '', text_field)).to eq(text_field.field_name)
      expect(helper.send(:determine_ticket_field_name, 'custom_name', text_field)).to eq('custom_name')
    end

    context 'build_date_element' do
      let(:date_field) { create_date_field }
      let(:date_only_field) { create_global_date_only_field }

      it 'renders date and time inputs when date_only is false and toggles active class' do
        html = helper.send(:build_date_element, form_builder, 'Label', 'ticket', 'some_date', date_field, Time.zone.parse('2024-05-20 13:45'), 'cls', ticket.workspace_id, false, nil, false, false, false)
        expect(html).to include('some_date_date')
        expect(html).to include('some_date_time')
        expect(html).to include('clear_date_time active')
      end

      it 'omits time input when date_only is true' do
        html = helper.send(:build_date_element, form_builder, 'Label', 'ticket', 'only_date', date_only_field, Time.zone.parse('2024-05-20'), 'cls', ticket.workspace_id, false, nil, false, false, false)
        expect(html).to include('only_date_date')
        expect(html).not_to include('only_date_time')
      end
    end

    context 'build_paragraph_element' do
      let(:paragraph_field) do
        field = create_custom_text_field(field_type: 'paragraph')
        field.update!(prefered_ff_col: 'cpf_11')
        field
      end

      it 'adds para-mini class and counter for mini paragraph fields' do
        html = helper.send(:build_paragraph_element, form_builder, 'Label', 'ticket', 'para_field', paragraph_field, 'text', 'cls', ticket.workspace_id, false, nil, false, false, false)
        expect(html).to include('para-mini')
        expect(html).to include('para-count')
      end
    end

    context 'build_dropdown_element' do
      let(:source_field) { Account.current.ticket_fields.where(field_type: :default_source).first }

      it 'uses default_source branch and respects active flag from src choices' do
        allow(source_field).to receive(:html_unescaped_src_choices).and_return({ choices: [['Email', 1]], active: false })
        html = helper.send(:build_dropdown_element, form_builder, 'Label', 'ticket', 'source', source_field, 1, 'cls', ticket.workspace_id, false, nil, false, false, false)
        expect(html).to include('select')
      end
    end

    context 'build_dropdown_blank_element' do
      let(:multiselect_field) { create_multiselect_dropdown_field }

      it 'routes to multi-select builder when field is multiselect and covers pagination true and false' do
        # pagination true
        allow(@account).to receive(:component_pagination?).and_return(true)
        html = helper.send(:build_dropdown_blank_element, form_builder, 'Label', 'ticket', 'ms_custom', multiselect_field, [{ id: 1 }], 'cls', ticket.workspace_id, false, nil, false, false, false)
        expect(html).to include('ticket_ms_field')

        # pagination false
        allow(@account).to receive(:component_pagination?).and_return(false)
        html2 = helper.send(:build_dropdown_blank_element, form_builder, 'Label', 'ticket', 'ms_custom', multiselect_field, [{ id: multiselect_field.picklist_values.first.display_id }], 'cls', ticket.workspace_id, false, nil, false, false, false)
        expect(html2).to include('multiple')
      end

      it 'sets empty selected_value when field_value not present for pagination true' do
        allow(@account).to receive(:component_pagination?).and_return(true)
        html = helper.send(:build_dropdown_blank_element, form_builder, 'Label', 'ticket', 'ms_custom2', multiselect_field, nil, 'cls', ticket.workspace_id, false, nil, false, false, false)
        expect(html).to include('ticket_ms_field')
        # value should be empty string when field_value is nil
        expect(html).to include('name="ticket[ms_custom2]"')
        expect(html).to include('value=""')
      end

      it 'sets empty selected array when field_value not present for pagination false' do
        allow(@account).to receive(:component_pagination?).and_return(false)
        html = helper.send(:build_dropdown_blank_element, form_builder, 'Label', 'ticket', 'ms_custom3', multiselect_field, nil, 'cls', ticket.workspace_id, false, nil, false, false, false)
        expect(html).to include('multiple')
        # no option should be preselected
        expect(html).not_to include('selected="selected"')
      end
    end

    context 'department field builders' do
      let(:dept_field) { Account.current.ticket_fields.where(field_type: :default_department).first }
      let(:department) { create_department }

      it 'chooses searchable department element when feature is enabled' do
        allow(helper).to receive(:department_search_enabled?).and_return(true)
        expect(helper).to receive(:render).with(partial: '/itil/departments/department_scripts', locals: hash_including(:department, :id, :allowclear, :workspace_id, :is_scoped_to_workspace)).and_return('SCRIPT')
        html = helper.send(:build_department_ticket_element, 'Label', 'ticket', 'department_id', dept_field, nil, 'cls', ticket.workspace_id, true)
        expect(html).to include('SCRIPT')
      end

      it 'passes provided department when field_value present and ticket is new' do
        allow(helper).to receive(:department_search_enabled?).and_return(true)
        helper.instance_variable_set(:@ticket, Helpdesk::Ticket.new)
        expect(Account.current.departments).to receive(:find_by).with(id: department.id).and_return(department)
        expect(helper).to receive(:render).with(
          partial: '/itil/departments/department_scripts',
          locals: hash_including(department: department, id: 'ticket_department_id')
        ).and_return('SCRIPT2')
        html = helper.send(:build_department_ticket_element, 'Label', 'ticket', 'department_id', dept_field, department.id, 'cls', ticket.workspace_id, true)
        expect(html).to include('SCRIPT2')
      end

      it 'passes provided department when field_value present and ticket is existing' do
        allow(helper).to receive(:department_search_enabled?).and_return(true)
        helper.instance_variable_set(:@ticket, ticket)
        expect(Account.current.departments).to receive(:find_by).with(id: department.id).and_return(department)
        expect(helper).to receive(:render).with(
          partial: '/itil/departments/department_scripts',
          locals: hash_including(department: department, id: 'ticket_department_id')
        ).and_return('SCRIPT2')
        html = helper.send(:build_department_ticket_element, 'Label', 'ticket', 'department_id', dept_field, department.id, 'cls', ticket.workspace_id, true)
        expect(html).to include('SCRIPT2')
      end

      it 'chooses standard department element when feature is disabled' do
        allow(helper).to receive(:department_search_enabled?).and_return(false)
        html = helper.send(:build_department_ticket_element, 'Label', 'ticket', 'department_id', dept_field, nil, 'cls', ticket.workspace_id, true)
        expect(html).to include('select')
      end

      it 'includes blank option only when appropriate' do
        # when new ticket (no department exists), include blank
        helper.instance_variable_set(:@ticket, Helpdesk::Ticket.new)
        opts = helper.send(:build_department_select_options, dept_field, nil)
        expect(opts).to include(:include_blank)

        # when existing ticket with department, no include_blank
        helper.instance_variable_set(:@ticket, ticket)
        allow(ticket).to receive(:department).and_return(department)
        opts2 = helper.send(:build_department_select_options, dept_field, department.id)
        expect(opts2).not_to include(:include_blank)
      end

      it 'department_exists_for_ticket? returns false for new ticket and truthy for existing with department' do
        # new ticket
        helper.instance_variable_set(:@ticket, Helpdesk::Ticket.new)
        expect(helper.send(:department_exists_for_ticket?)).to be false

        # existing ticket with department
        helper.instance_variable_set(:@ticket, ticket)
        allow(ticket).to receive(:department).and_return(department)
        expect(helper.send(:department_exists_for_ticket?)).to eq(department)
      end
    end

    it 'returns content details for custom content fields' do
      html = helper.send(:build_content_element, form_builder, 'Label', 'ticket', 'content', content_field, nil, 'cls', ticket.workspace_id, false, nil, false, false, false)
      expect(html).to eq(CGI.unescapeHTML(content_field.field_options['content_details']))
    end

    context 'checkbox element' do
      let(:checkbox_field) { create_custom_field_ticket('cf_bool', :checkbox) }
      let(:checkbox_field2) { create_custom_field_ticket('cf_bool2', :checkbox) }

      it 'renders checkbox with id when pl_value_id present and wraps with label' do
        html = helper.send(:build_checkbox_element, form_builder, 'Label', 'ticket', 'custom_checkbox', checkbox_field, true, 'cls', ticket.workspace_id, false, '123', false, true, false)
        expect(html).to include('id="ticket_custom_checkbox_123"')
        expect(html).to include('checkbox-group')
      end

      it 'renders required checkbox via check_box_tag when required is true, else check_box' do
        req_html = helper.send(:build_checkbox_element, form_builder, 'Label', 'ticket', 'field_a', checkbox_field2, '1', 'cls', ticket.workspace_id, false, nil, false, true, false)
        non_req_html = helper.send(:build_checkbox_element, form_builder, 'Label', 'ticket', 'field_b', checkbox_field2, false, 'cls', ticket.workspace_id, false, nil, false, false, false)
        expect(req_html).to include('type="checkbox"')
        expect(non_req_html).to include('type="checkbox"')
      end
    end

    context 'html paragraph helpers' do
      let(:description_field) { Account.current.ticket_fields.where(field_type: :default_description).first }
      let(:subject_field) { Account.current.ticket_fields.where(field_type: :default_subject).first }

      it 'adds required_redactor class in widget builder when required' do
        html = helper.send(:build_widget_html_element, form_builder, 'Label', 'description_html', 'val', 'cls', true)
        expect(html).to include('required_redactor')
      end

      it 'does not add required_redactor class in widget builder when not required' do
        html = helper.send(:build_widget_html_element, form_builder, 'Label', 'description_html', 'val', 'cls', false)
        expect(html).not_to include('required_redactor')
      end

      it 'appends editor insert buttons for default_description field' do
        expect(helper).to receive(:render).with(partial: 'helpdesk/tickets/show/editor_insert_buttons', locals: { cntid: 'tkt-cr' }).and_return('<div>buttons</div>')
        html = helper.send(:build_standard_html_element, form_builder, 'Label', 'ticket', 'description_html', description_field, 'val', 'cls', false)
        expect(html).to include('buttons')
      end

      it 'does not append editor insert buttons for non-description fields' do
        html = helper.send(:build_standard_html_element, form_builder, 'Label', 'ticket', 'subject', subject_field, 'val', 'cls', false)
        expect(html).not_to include('editor_insert_buttons')
        expect(html).not_to include('tkt-cr')
      end

      it 'prepare_html_element_class respects object_name and field' do
        cls = helper.send(:prepare_html_element_class, 'base', true, 'ticket', description_field)
        expect(cls).to include('required_redactor')
        expect(cls).to include('ta_insert_cr')

        cls2 = helper.send(:prepare_html_element_class, 'base', true, :template_data.to_s, description_field)
        expect(cls2).not_to include('required_redactor')
      end
    end

    context 'email element' do
      let(:email_field_with_portal_cc) do
        field = create_custom_field_ticket('cf_email', :text)
        field.update!(field_options: field.field_options.merge('portalcc' => true, 'portalcc_to' => 'all'))
        field
      end

      let(:email_field_with_portal_cc2) do
        field = create_custom_field_ticket('cf_email2', :text)
        field.update!(field_options: field.field_options.merge('portalcc' => true, 'portalcc_to' => 'all'))
        field
      end

      let(:email_field_with_portal_cc3) do
        field = create_custom_field_ticket('cf_email3', :text)
        field.update!(field_options: field.field_options.merge('portalcc' => true, 'portalcc_to' => 'all'))
        field
      end

      let(:email_field_without_portal_cc) do
        field = create_custom_field_ticket('cf_email4', :text)
        field.update!(field_options: field.field_options.merge('portalcc' => false))
        field
      end

      it 'adds cc block for portal cc field and name field when user absent' do
        allow(helper).to receive(:controller_name).and_return('tickets')
        allow(helper).to receive(:current_user).and_return(nil)
        html = helper.send(:build_email_element, form_builder, 'Label', 'ticket', 'email', email_field_with_portal_cc, 'a@b.com', 'cls', ticket.workspace_id, false, nil, false, false, false)
        expect(html).to include('name_field')
      end

      it 'does not add cc or name field when editing' do
        allow(helper).to receive(:controller_name).and_return('tickets')
        expect(helper).not_to receive(:add_cc_field_tag)
        html = helper.send(:build_email_element, form_builder, 'Label', 'ticket', 'email', email_field_with_portal_cc2, 'a@b.com', 'cls', ticket.workspace_id, true, nil, false, false, false)
        expect(html).not_to include('name_field')
      end

      it 'does not add cc when controller is feedback_widget but still adds name when user absent' do
        allow(helper).to receive(:controller_name).and_return('feedback_widget')
        allow(helper).to receive(:current_user).and_return(nil)
        expect(helper).not_to receive(:add_cc_field_tag)
        html = helper.send(:build_email_element, form_builder, 'Label', 'ticket', 'email', email_field_with_portal_cc3, 'a@b.com', 'cls', ticket.workspace_id, false, nil, false, false, false)
        expect(html).to include('name_field')
      end

      it 'does not add cc when portal cc is disabled but may add name field' do
        allow(helper).to receive(:controller_name).and_return('tickets')
        allow(helper).to receive(:current_user).and_return(nil)
        expect(helper).not_to receive(:add_cc_field_tag)
        html = helper.send(:build_email_element, form_builder, 'Label', 'ticket', 'email', email_field_without_portal_cc, 'a@b.com', 'cls', ticket.workspace_id, false, nil, false, false, false)
        expect(html).to include('name_field')
      end
    end

    context 'field final container helpers' do
      let(:lookup_field) do
        field = create_ticket_lookup_field(data_source: 4)
        field.ml_prediction = true
        field
      end
      let(:non_lookup_field) { create_custom_field_ticket('cf_text_non_lookup', :text) }

      it 'adds dynamic_lookup, ml_predicted, hide and field_label_qa attrs when applicable' do
        field_name = 'lf_' + lookup_field.name
        helper.instance_variable_set(:@br_show_hide_fields, [field_name])

        fd_class = helper.send(:build_field_class, 'dropdown_blank', lookup_field, field_name)
        expect(fd_class).to include('dynamic_lookup')
        expect(fd_class).to include('ml_predicted')
        expect(fd_class).to include('hide')

        opts = helper.send(:build_field_options, 'cls', content_field, 'fld', 'val')
        expect(opts[:data][:field_label_qa]).to eq(CGI.unescapeHTML(content_field.label))
      end

      it 'does not add dynamic_lookup for non-lookup fields' do
        fd_class = helper.send(:build_field_class, 'text', non_lookup_field, non_lookup_field.field_name)
        expect(fd_class).not_to include('dynamic_lookup')
      end
    end
  end

  describe '#nav_bar' do
    context 'when journeys feature is enabled and employee_onboarding feature is not available' do
      before do
        user = add_test_agent(Account.current)
        user.make_current
        allow(Account.current).to receive(:features_included?).and_return(true)
        allow(Account.current).to receive(:features_included?).with(:employee_onboarding).and_return(false)
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
      end

      context 'when user has access to journeys and offboarding modules' do
        before do
          allow(current_user).to(receive(:user_workspaces).and_return(false))
          allow(current_user).to(receive(:user_workspaces).with(:view_journey_requests).and_return(true))
          allow(current_user).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(true))
        end

        it 'shows journey requests and offboarding reqeusts as nested menu in left nav' do
          journey_menu = agent_tabs.detect { |tab| tab[2] == :journeys }
          journeys_path_params = journey_menu[0][0]
          offboarding_path_params = journey_menu[0][2]  # [0]=journeys, [1]=journey_activities, [2]=offboarding
          expect(journeys_path_params[0]).to eq('/a/journeys/requests')
          expect(offboarding_path_params[0]).to eq('/a/employees/offboarding-requests')
        end
      end

      context 'when user has access only to journey request module' do
        before do
          allow(current_user).to(receive(:user_workspaces).and_return(false))
          allow(current_user).to(receive(:user_workspaces).with(:view_journey_requests).and_return(true))
        end

        it 'shows journey requests directly in left nav' do
          journeys_path_params = agent_tabs.detect { |tab| tab[3] == 'journeys' }
          expect(journeys_path_params[0]).to eq('/a/journeys/requests')
        end
      end

      context 'when user has access only to offboarding request module' do
        before do
          allow(current_user).to(receive(:user_workspaces).and_return(false))
          allow(current_user).to(receive(:user_workspaces).with(:view_all_offboarding_requests).and_return(true))
        end

        it 'shows offboarding requests directly in left nav' do
          offboarding_path_params = agent_tabs.detect { |tab| tab[3] == 'journeys' }
          expect(offboarding_path_params[0]).to eq('/a/employees/offboarding-requests')
        end
      end
    end
  end
  describe '#new_ticket_button' do
    before do
      allow(helper).to receive(:privilege?).with(:helpdesk_actions).and_return(true)
      allow(helper).to receive(:feature?).and_return(false)
      allow(helper).to receive(:current_account).and_return(@account)
    end

    context 'when account is in itsm mode' do
      context 'when current user is not present' do
        before do
          allow(helper).to receive(:current_user).and_return(nil)
        end

        it 'does not show new client button' do
          result = helper.send(:new_ticket_button)
          expect(result).not_to include('Create a client')
        end
      end
      context 'when user has manage_workspace privilege' do
        before do
          test_role = create_role(privilege_list: %w[manage_workspace], role_type: Role::ROLE_TYPES[:admin])
          test_agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          allow(helper).to receive(:current_user).and_return(test_agent)
        end

        it 'does not show new client button' do
          result = helper.send(:new_ticket_button)
          expect(result).not_to include('Create a client')
        end
      end

      context 'when user does not have manage_workspace privilege' do
        before do
          test_role = create_role(privilege_list: %w[view_admin], role_type: Role::ROLE_TYPES[:admin])
          test_agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          allow(helper).to receive(:current_user).and_return(test_agent)
        end

        it 'does not show new client button' do
          result = helper.send(:new_ticket_button)
          expect(result).not_to include('Create a client')
        end
      end
    end

    context 'when account is in msp mode', account_mode: :msp do
      context 'when current user is not present' do
        before do
          allow(helper).to receive(:current_user).and_return(nil)
        end

        it 'does not show new client button' do
          result = helper.send(:new_ticket_button)
          expect(result).not_to include('Create a client')
        end
      end

      context 'when user does not have manage_workspace privilege' do
        before do
          test_role = create_role(privilege_list: %w[view_admin], role_type: Role::ROLE_TYPES[:admin])
          test_agent = add_test_agent(@account, role: test_role.id)
          allow(helper).to receive(:current_user).and_return(test_agent)
          test_agent.make_current
        end

        it 'does not show new client button' do
          result = helper.send(:new_ticket_button)
          expect(result).not_to include('Create a client')
        end

        it 'has client in agent tabs' do
          client_tab = agent_tabs.detect { |tab| tab[1] == :clients }
          expect(client_tab.include?('/a/clients')).to be_truthy
        end
      end

      context 'when user has manage_workspace privilege' do
        before do
          test_role = create_role(privilege_list: %w[manage_workspace], role_type: Role::ROLE_TYPES[:admin])
          test_agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          allow(helper).to receive(:current_user).and_return(test_agent)
          test_agent.make_current
        end

        it 'shows new client button' do
          result = helper.send(:new_ticket_button)
          expect(result).to include('Create a client')
        end

        it 'has client in agent tabs' do
          client_tab = agent_tabs.detect { |tab| tab[1] == :clients }
          expect(client_tab.include?('/a/clients')).to be_truthy
        end
      end

      context 'when to show journeys button' do
        context 'when account is in itsm mode' do
          context 'when journeys are not enabled for the account' do
            before do
              test_role = create_role(privilege_list: [], role_type: Role::ROLE_TYPES[:admin])
              test_agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
              allow(helper).to receive(:current_user).and_return(test_agent)
              allow(Account.current).to receive(:journeys_enabled?).and_return(false)
            end

            it 'does not show the journeys button' do
              result = helper.send(:new_ticket_button)
              expect(result).not_to include('i-journeys')
            end
          end

          context 'when journeys are enabled for the account' do
            before do
              test_role = create_role(privilege_list: [], role_type: Role::ROLE_TYPES[:admin])
              test_agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
              allow(helper).to receive(:current_user).and_return(test_agent)
              allow(Account.current).to receive(:journeys_enabled?).and_return(true)
            end

            context 'when initiate_journey_access? is true' do
              before do
                allow(helper).to receive(:initiate_journey_access?).and_return(true)
              end

              it 'shows the journeys button' do
                result = helper.send(:new_ticket_button)
                expect(result).to include('i-journeys')
              end
            end

            context 'when initiate_journey_access? is false but current_user has :view_admin privilege' do
              before do
                test_role = create_role(privilege_list: %w[view_admin], role_type: Role::ROLE_TYPES[:admin])
                test_agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
                allow(helper).to receive(:current_user).and_return(test_agent)
                allow(helper).to receive(:initiate_journey_access?).and_return(false)
              end

              it 'shows the journeys button' do
                result = helper.send(:new_ticket_button)
                expect(result).to include('i-journeys')
              end
            end

            context 'when initiate_journey_access? is false and current_user is nil' do
              before do
                allow(helper).to receive(:current_user).and_return(nil)
                allow(helper).to receive(:initiate_journey_access?).and_return(false)
                allow(Account.current).to receive(:journeys_enabled?).and_return(true)
              end

              it 'does not show the journeys button' do
                result = helper.send(:new_ticket_button)
                expect(result).not_to include('i-journeys')
              end
            end
          end
        end
      end
    end

    context 'when fetching freshchat account' do
      it 'returns nil if disabled in dev env' do
        ENV['DEV_CONTAINER'] = 'true'
        expect(@account.freshchat_account).to be_nil
        ENV['DEV_CONTAINER'] = nil
      end
    end

    context 'Admin Trial User' do

      let(:subscription) { double('Subscription', trial?: trial) }
      let(:trial) { true }
      let(:admin_email) { 'admin@example.com' }
      let(:user_email) { 'admin@example.com' }
      let(:cloned_account) { false }

      before do
        allow(helper).to receive(:current_account).and_return(double('Account',
                                                                     subscription_from_cache: subscription,
                                                                     admin_email: admin_email,
                                                                     cloned_account?: cloned_account
                                                              ))
        allow(helper).to receive(:current_user).and_return(double('User', email: user_email))
      end

      context 'when all conditions are met' do
        it 'returns true' do
          expect(helper.admin_trial_user?).to be true
        end
      end

      context 'when subscription is not trial' do
        let(:trial) { false }

        it 'returns false' do
          expect(helper.admin_trial_user?).to be false
        end
      end

      context 'when user email is not admin email' do
        let(:user_email) { 'user@example.com' }
        it 'returns false' do
          expect(helper.admin_trial_user?).to be false
        end
      end

      context 'when user is nil' do
        it 'returns false' do
          allow(helper).to receive(:current_user).and_return(nil)
          expect(helper.send(:admin_trial_user?)).to be false
        end
      end

      context 'when account is cloned' do
        let(:cloned_account) { true }
        it 'returns false' do
          expect(helper.admin_trial_user?).to be false
        end
      end

      context 'when all conditions are met' do
        it 'returns true and sets @admin_trial_user?' do
          helper.instance_variable_set(:@admin_trial_user, true)
          expect(helper.send(:admin_trial_user?)).to be true
        end
      end
    end
    context 'when to initiate_journey_access' do
      context 'when journeys are not enabled for the account' do
        before do
          test_role = create_role(privilege_list: %w[view_admin], role_type: Role::ROLE_TYPES[:admin])
          test_agent = add_test_agent(@account, role: test_role.id)
          allow(helper).to receive(:current_user).and_return(test_agent)
          test_agent.make_current
          allow(Account.current).to receive(:journeys_enabled?).and_return(false)
        end

        it 'returns false' do
          result = helper.send(:initiate_journey_access?)
          expect(result).to eq(false)
        end
      end

      context 'when journeys are enabled but current_user is not present' do
        before do
          allow(helper).to receive(:current_user).and_return(nil)
          allow(Account.current).to receive(:journeys_enabled?).and_return(true)
          allow(::Journeys::ApiHelper).to receive(:fetch_data).and_return(nil)
        end

        it 'returns false' do
          result = helper.send(:initiate_journey_access?)
          expect(result).to eq(false)
        end
      end

      context 'when journeys are enabled and current_user is present but response is nil' do
        before do
          test_role = create_role(privilege_list: %w[view_admin], role_type: Role::ROLE_TYPES[:admin])
          test_agent = add_test_agent(@account, role: test_role.id)
          allow(helper).to receive(:current_user).and_return(test_agent)
          test_agent.make_current
          allow(Account.current).to receive(:journeys_enabled?).and_return(true)
          allow(::Journeys::ApiHelper).to receive(:fetch_data).and_return(nil)
        end

        it 'returns false' do
          result = helper.send(:initiate_journey_access?)
          expect(result).to eq(false)
        end
      end

      context 'when journeys are enabled and current_user is present and response is valid' do
        before do
          test_role = create_role(privilege_list: %w[view_admin], role_type: Role::ROLE_TYPES[:admin])
          test_agent = add_test_agent(@account, role: test_role.id)
          allow(helper).to receive(:current_user).and_return(test_agent)
          test_agent.make_current
          allow(Account.current).to receive(:journeys_enabled?).and_return(true)
          allow(::Journeys::ApiHelper).to receive(:fetch_data).and_return({ 'result' => true })
        end

        it 'returns true when response is valid' do
          result = helper.send(:initiate_journey_access?)
          expect(result).to eq(true)
        end
      end

      context 'when journeys are enabled and current_user is present but response is false' do
        before do
          test_role = create_role(privilege_list: %w[view_admin], role_type: Role::ROLE_TYPES[:admin])
          test_agent = add_test_agent(@account, role: test_role.id)
          allow(helper).to receive(:current_user).and_return(test_agent)
          test_agent.make_current
          allow(Account.current).to receive(:journeys_enabled?).and_return(true)
          allow(::Journeys::ApiHelper).to receive(:fetch_data).and_return({ 'result' => false })
        end

        it 'returns false when response is false' do
          result = helper.send(:initiate_journey_access?)
          expect(result).to eq(false)
        end
      end
    end
  end

  describe '#vue_page_transition_builder' do
    let(:options) { {} }
    let(:tab_name) { :test_tab }

    context 'when Vue::Constants::ROUTES has the tab_name' do
      before do
        allow(Vue::Constants::ROUTES).to receive(:[]).with(tab_name).and_return({ route: '/vue/path' })
      end

      it 'calls vue_data_attribute_builder with tab_name and options' do
        expect(helper).to receive(:vue_data_attribute_builder).with(tab_name, options)
        helper.vue_page_transition_builder(tab_name, options)
      end
    end

    context 'when Vue::Constants::ROUTES does not have the tab_name' do
      before do
        allow(Vue::Constants::ROUTES).to receive(:[]).with(tab_name).and_return(nil)
      end

      it 'does not call vue_data_attribute_builder' do
        expect(helper).not_to receive(:vue_data_attribute_builder)
        helper.vue_page_transition_builder(tab_name, options)
      end
    end
  end

  describe '#vue_data_attribute_builder' do
    let(:options) { {} }
    let(:tab_name) { :test_tab }
    let(:vue_route) { { route: '/vue/path' } }

    before do
      allow(Vue::Constants::ROUTES).to receive(:[]).with(tab_name).and_return(vue_route)
    end

    it 'adds data-modern-transition and data-pjax attributes to options' do
      helper.vue_data_attribute_builder(tab_name, options)
      expect(options[:"data-modern-transition"]).to eq(vue_route.to_json)
      expect(options[:"data-pjax"]).to eq('#vue-body-content')
    end
  end

  describe '#pjax_link_to with vue_route' do
    let(:title) { 'Test Link' }
    let(:url) { '/test/url' }
    let(:options) { {} }
    let(:vue_route) { { route: '/vue/path' } }

    it 'sets data-modern-transition and data-pjax attributes for vue routes' do
      result = helper.pjax_link_to(title, url, options, nil, nil, vue_route)
      expect(result).to include('data-modern-transition')
      expect(result).to include('data-pjax="#vue-body-content"')
    end
  end

  describe '#render_association_detach_links' do
    it 'generates a link with correct attributes' do
      path = '/test/path'
      link_class = 'test-class'
      modal_title = 'Test Modal'
      data_target = '#test-modal'

      # This specifically tests link_to "", path, with all the attributes
      result = helper.render_association_detach_links(path, link_class, modal_title, data_target)

      expect(result).to include('href="/test/path"')
      expect(result).to include('class="test-class"')
      expect(result).to include('title="Test Modal"')
      expect(result).to include('data-target="#test-modal"')
      expect(result).to include('rel="freshdialog"')
      expect(result).to include('data-submit-loading')
      expect(result).to include('data-submit-label')
      expect(result).to include('data-close-label')
    end

    it 'handles empty string as link text' do
      # Testing the specific link_to call
      result = helper.render_association_detach_links('/path', 'class', 'title', '#target')
      expect(result).to match(%r{<a[^>]*></a>}) # Empty link content
    end
  end

  describe '#agent_tabs' do
    before do
      user = add_test_agent(@account)
      user.make_current
      allow(helper).to receive(:current_user).and_return(user)
      allow(helper).to receive(:current_account).and_return(@account)
    end

    context 'when admin_home_privilege is true' do
      before do
        allow_any_instance_of(User).to receive(:user_workspaces).and_call_original
        allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return([Account.current.workspaces.primary_workspace])
        allow(helper).to receive(:admin_setting_privilege).and_return(false)
        allow(helper).to receive(:resource_locator).with('admin_home_index', :index).and_return('/admin/home')
        allow(helper).to receive(:feature?).and_return(false)
        allow(helper).to receive(:privilege?).and_return(false)
        allow(helper).to receive(:allowed_in_portal?).and_return(false)
      end

      it 'includes admin tab in the mapper' do
        # This specifically tests: mapper << [ resource_locator('admin_home_index', :index), :admin, admin_home_privilege, :"settings"] if admin_home_privilege
        @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
        tabs = helper.agent_tabs
        admin_tab = tabs.find { |tab| tab[1] == :admin }
        expect(admin_tab).to be_present
        expect(admin_tab[0]).to eq('/admin/home')
        expect(admin_tab[1]).to eq(:admin)
        expect(admin_tab[2]).to be_truthy # admin_home_privilege
        expect(admin_tab[3]).to eq(:"settings")
      end

      it 'appends admin tab to existing mapper array' do
        tabs = helper.agent_tabs
        # Verify that the admin tab is added to the end of the mapper array
        last_tab = tabs.last
        expect(last_tab[1]).to eq(:admin)
      end
    end

    context 'when admin_home_privilege is false' do
      before do
        allow_any_instance_of(User).to receive(:user_workspaces).and_call_original
        allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return([])
        allow(helper).to receive(:admin_setting_privilege).and_return(false)
        allow(helper).to receive(:feature?).and_return(false)
        allow(helper).to receive(:privilege?).and_return(false)
        allow(helper).to receive(:allowed_in_portal?).and_return(false)
      end

      it 'does not include admin tab in the mapper' do
        @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
        tabs = helper.agent_tabs
        admin_tab = tabs.find { |tab| tab[1] == :admin }
        expect(admin_tab).to be_nil
      end

      it 'returns mapper without admin tab appended' do
        @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
        tabs = helper.agent_tabs
        admin_tabs = tabs.select { |tab| tab[1] == :admin }
        expect(admin_tabs).to be_empty
      end
    end

    context 'when admin_home_privilege changes dynamically' do
      it 'conditionally adds admin tab based on privilege' do
        # First test with false
        @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
        allow_any_instance_of(User).to receive(:user_workspaces).and_call_original
        allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return([])
        allow(helper).to receive(:feature?).and_return(false)
        allow(helper).to receive(:privilege?).and_return(false)
        allow(helper).to receive(:allowed_in_portal?).and_return(false)
        tabs_without_admin = helper.agent_tabs
        expect(tabs_without_admin.find { |tab| tab[1] == :admin }).to be_nil

        # Then test with true
        allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return([Account.current.workspaces.primary_workspace])
        allow(helper).to receive(:resource_locator).with('admin_home_index', :index).and_return('/admin/home')
        tabs_with_admin = helper.agent_tabs
        expect(tabs_with_admin.find { |tab| tab[1] == :admin }).to be_present
      end
    end

    context '#journey_placeholders' do
      it 'should return journey placeholders when journeys flag is turned on and workflow_module is true' do
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
        placeholders = ticket_placeholders(true)
        expect(placeholders[:employee_journeys]).to eq([['{{ticket.journey_request.id}}', 'Journey request ID', '', 'journey_request_id']])
      end

      it 'should not return journey placeholders when journeys flag is turned off' do
        allow(Account.current).to receive(:journeys_enabled?).and_return(false)
        placeholders = ticket_placeholders(true)
        expect(placeholders[:employee_journeys]).to be_nil
      end

      it 'should not return journey placeholders when workflow module is false' do
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
        placeholders = ticket_placeholders(false)
        expect(placeholders[:employee_journeys]).to be_nil
      end
    end

    context 'is_assets_enabled flag' do

      let(:inventory_tab_index) { 12 }

      before(:each) do
        allow(helper).to receive(:feature?).and_return(false)
        allow(helper).to receive(:privilege?).and_return(false)
        allow(helper).to receive(:allowed_in_portal?).and_return(false)
        allow(helper).to receive(:itam_powered_from_d42?).and_return(false)
      end

      it "should return 'inventory' label in fs group tab if is_assets_enabled is set to true" do
        allow(helper).to receive(:is_assets_enabled?).and_return(true)
        tabs = helper.agent_tabs
        expect(tabs[inventory_tab_index][0][0][1]).to be_eql(:inventory)
      end

      it "should return 'assets' label in fs group tab if is_assets_enabled is set to false" do
        allow(helper).to receive(:is_assets_enabled?).and_return(false)
        tabs = helper.agent_tabs
        expect(tabs[inventory_tab_index][0][0][1]).to be_eql(:assets)
      end

    end

    context 'd42 groups tab' do

      let(:inventory_tab_index) { 12 }

      before(:each) do
        allow(helper).to receive(:feature?).and_return(false)
        allow(helper).to receive(:privilege?).and_return(false)
        allow(helper).to receive(:allowed_in_portal?).and_return(false)
        allow(helper).to receive(:itam_powered_from_d42?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(:software_asset_management).and_return(true)
      end

      it "should return show 'inventory & software' label in d42 group tab if user has view ci privilege" do
        allow(helper).to receive(:any_workspace_privilege?).and_call_original
        allow(helper).to receive(:any_workspace_privilege?).with(:view_ci).and_return(true)
        tabs = helper.agent_tabs
        expect(tabs[inventory_tab_index][0][0][1]).to be_eql(:inventory)
        expect(tabs[inventory_tab_index][0][1][1]).to be_eql(:software)
        expect(tabs[inventory_tab_index][0][0][2]).to be_truthy
        expect(tabs[inventory_tab_index][0][1][2]).to be_truthy
      end

      it "should return not show 'inventory & software' label in d42 group tab if user does not have view ci privilege" do
        allow(helper).to receive(:any_workspace_privilege?).and_call_original
        allow(helper).to receive(:any_workspace_privilege?).with(:view_ci).and_return(false)
        tabs = helper.agent_tabs
        expect(tabs[inventory_tab_index][0][0][1]).to be_eql(:inventory)
        expect(tabs[inventory_tab_index][0][1][1]).to be_eql(:software)
        expect(tabs[inventory_tab_index][0][0][2]).to be_falsey
        expect(tabs[inventory_tab_index][0][1][2]).to be_falsey
      end
    end

    context 'validate visibility of workload tab for user' do
      before(:each) do
        @workload_user = add_test_agent(@account)
        @workload_user.make_current
        allow(helper).to receive(:current_user).and_return(@workload_user)
        allow(helper).to receive(:feature?).and_return(false)
        allow(helper).to receive(:privilege?).and_return(false)
        allow(helper).to receive(:allowed_in_portal?).and_return(false)
      end

      it 'should not display workload tab when user cannot view workloads' do
        allow(helper).to receive(:can_view_workloads?).and_return(false)
        tabs = helper.agent_tabs
        workload_tab_index = tabs.find_index { |t| t.is_a?(Array) && t[1] == :workload }
        expect(workload_tab_index).not_to be_nil
        expect(tabs[workload_tab_index][2]).to be_falsey
      end

      it 'should not display workload tab if user can view workloads but cannot manage members workload' do
        allow(helper).to receive(:can_view_workloads?).and_return(true)
        allow(@workload_user).to receive(:manage_members_workload?).and_return(false)
        tabs = helper.agent_tabs
        workload_tab_index = tabs.find_index { |t| t.is_a?(Array) && t[1] == :workload }
        expect(workload_tab_index).not_to be_nil
        expect(tabs[workload_tab_index][2]).to be_falsey
      end

      it 'should display workload tab if user can view workloads and manage members workload' do
        allow(helper).to receive(:can_view_workloads?).and_return(true)
        allow(@workload_user).to receive(:manage_members_workload?).and_return(true)
        tabs = helper.agent_tabs
        workload_tab_index = tabs.find_index { |t| t.is_a?(Array) && t[1] == :workload }
        expect(workload_tab_index).not_to be_nil
        expect(tabs[workload_tab_index][2]).to be_truthy
      end

    end

  end

  describe '#link_to_user' do
    let(:user) { add_test_agent(@account).make_current }
    let(:primary_workspace) { Account.current.workspaces.primary_workspace }
    let(:ticket) { create_ticket(workspace_id: primary_workspace.display_id, requester_id: user.id) }

    context 'when user has :view_contacts privilege for the ticket workspace' do
      before do
        allow(helper).to receive(:privilege?).with(:view_contacts, nil, options: { workspace_id: ticket.workspace_id }).and_return(true)
      end

      it 'renders a link to the user' do
        result = helper.link_to_user(user, { workspace_id: ticket.workspace_id })
        expect(result).to include("href=\"/users/#{user.id}\"")
        expect(result).to include("data-contact-id=\"#{user.id}\"")
      end
    end

    context 'when user does NOT have :view_contacts privilege for the ticket workspace' do
      it 'renders the user name in a strong tag' do
        allow(helper).to receive(:privilege?).and_return(false)
        result = helper.link_to_user(user)
        expect(result).to include('<strong')
        expect(result).not_to include("href=\"/users/#{user.id}\"")
        expect(result).to include(user.deactivated_name_with_crown_without_suffix)
      end
    end
  end

  describe '#user_notification_prefs' do
    before do
      user = add_test_agent(@account)
      user.make_current
      allow(helper).to receive(:current_account).and_return(@account)
      allow(helper).to receive(:current_user).and_return(user)
      allow(helper).to receive(:feature?).and_return(true)
    end

    context 'when itsm_category_hierarchy? is true' do
      it 'includes category_move_completed' do
        allow(Account).to receive_message_chain(:current, :itsm_category_hierarchy?).and_return(true)
        prefs = helper.user_notification_prefs.map { |h| h[:text] }
        expect(prefs).to include('category_move_completed')
      end
    end

    context 'when itsm_category_hierarchy? is false' do
      it 'does not include category_move_completed' do
        allow(Account).to receive_message_chain(:current, :itsm_category_hierarchy?).and_return(false)
        prefs = helper.user_notification_prefs.map { |h| h[:text] }
        expect(prefs).not_to include('category_move_completed')
      end

      it 'When Account current is not set during perf retrieval' do
        allow(Account).to receive(:current).and_return(nil)
        allow(helper).to receive(:current_user).and_return(double(agent?: false, access_new_gen_pm?: false))
        prefs = helper.user_notification_prefs.map { |h| h[:text] }
        expect(prefs).not_to include('category_move_completed')
      end
    end

    context 'when user has journeys feature' do
      before do
        test_agent = add_test_esm_agent(Account.current)
        test_agent.make_current
        allow_any_instance_of(described_class).to receive(:current_user).and_return(test_agent)
        allow_any_instance_of(described_class).to receive(:current_account).and_return(Account.current)
        allow(helper).to receive(:feature?).and_return(false)
        allow(Account.current).to receive(:journeys_enabled?).and_return(true)
      end

      it 'renders journey notification preferences' do
        result = helper.user_notification_prefs
        journey_entries = result.select { |entry| entry[:text].start_with?('journey_') }
        expect(journey_entries.count).to eq(8)
      end
    end
  end

  describe '#bootstrap_user' do
    let(:user) { add_test_agent(@account) }

    before do
      user.make_current
      helper.extend(ModernUiHelper)
      allow(helper).to receive(:current_user).and_return(user)
      allow(helper).to receive(:current_account).and_return(@account)
      allow(helper).to receive(:is_assumed_user?).and_return(false)
      allow(helper).to receive(:safe_send).and_return('csrf_token')
      allow(helper).to receive(:show_nps_survey?).and_return(false)
      allow(helper).to receive(:year_in_review_enabled?).and_return(false)
      allow(helper).to receive(:sys_admin_banner_enabled?).and_return(false)
      allow(helper).to receive(:department_search_enabled?).and_return(false)
      allow(helper).to receive(:scope_with_view_change_privilege).and_return([])
      allow(helper).to receive(:groups_and_scope_with_view_change_privilege).and_return({})
      allow(helper).to receive(:user_properties).and_return({})
      allow(helper).to receive(:add_wlm_specific_user_data).and_return(nil)
      allow(user).to receive(:abilities).and_return([])
      allow(user).to receive(:scoped_abilities).and_return([])
      allow(user).to receive(:active?).and_return(true)
      allow(user).to receive(:primary_email).and_return(double(verified?: true))
      allow(user).to receive(:preferences).and_return({agent_preferences: {}})
      allow(user).to receive(:is_admin?).and_return(false)
      allow(user).to receive(:agent?).and_return(true)
      allow(user).to receive(:business_agent?).and_return(false)
      allow(user).to receive(:onboarding_user?).and_return(false)
      allow(user).to receive(:offboarding_user?).and_return(false)
      allow(user).to receive(:allowed_workspace_ids).and_return([])
      allow(user).to receive(:privilege?).with(:admin_tasks, nil, options: { account_level_access: true }).and_return(false)
      allow(user).to receive(:privilege?).with(:manage_workspace, nil, options: { account_level_access: true }).and_return(false)
      allow(user).to receive(:privilege?).with(:view_admin).and_return(false)
      allow(user).to receive(:privilege?).with(:admin_tasks).and_return(false)
      allow(user).to receive(:user_roles).and_return(double(exists?: false))
      allow(user).to receive(:requester_with_pm_access?).and_return(false)
      allow(user).to receive(:privilege_groups_from_cache_esm).and_return([])
      allow(user).to receive(:agent_groups).and_return([])
      allow(user).to receive(:agent).and_return(double(get_scope: {}, get_combined_scope: {}, default_dashboard: nil))
      allow(user).to receive(:unaccessible_group_ids_to_user).and_return([])
      allow(user).to receive(:privileged_groups).and_return([])
      allow(user).to receive(:privileged_workspace_from_cache).and_return({})
      allow(user).to receive(:permissible_scoped_modules).and_return([])
      allow(user).to receive(:unaccessible_workspace_ids_to_user).and_return([])
      allow(user).to receive(:copilot_sidebar_enabled_for_addon?).and_return(false)
      allow(@account).to receive(:collaboration_enabled?).and_return(false)
      allow(@account).to receive(:workload_management_enabled?).and_return(false)
    end

    describe 'insights settings test' do
      let(:mock_user) do
        double('User',
              id: 1,
              name: 'Test User',
              email: 'test@example.com',
              avatar_url: nil,
              active?: true,
              primary_email: double(verified?: true),
              preferences: {agent_preferences: {}},
              is_admin?: false,
              agent?: true,
              business_agent?: false,
              onboarding_user?: false,
              offboarding_user?: false,
              language: 'en',
              time_zone: 'UTC',
              time_format: '12h',
              abilities: [],
              scoped_abilities: [],
              privilege?: false,
              user_roles: double(exists?: false),
              requester_with_pm_access?: false,
              privilege_groups_from_cache_esm: [],
              agent_groups: [],
              agent: double(get_scope: {}, get_combined_scope: {}, default_dashboard: nil),
              unaccessible_group_ids_to_user: [],
              privileged_groups: [],
              privileged_workspace_from_cache: {},
              permissible_scoped_modules: [],
              unaccessible_workspace_ids_to_user: [],
              allowed_workspace_ids: [],
              is_reporting_manager?: false)
      end

      describe 'insights settings behavior' do
        let(:mock_account) { double('Account') }

        before do
          allow(mock_account).to receive(:collaboration_enabled?).and_return(false)
          allow(mock_account).to receive(:workload_management_enabled?).and_return(false)
          allow(mock_account).to receive(:admin_email).and_return('admin@example.com')
          allow(mock_user).to receive(:copilot_sidebar_enabled_for_addon?).and_return(false)
          allow(mock_user).to receive(:copilot_sidebar_enabled_for_exception?).and_return(false)
        end
        it 'sets insights settings to false when mee_insights_settings? is false' do
          allow(helper).to receive(:current_account).and_return(mock_account)
          allow(mock_account).to receive(:mee_insights_settings?).and_return(false)
          allow(helper).to receive(:current_user).and_return(mock_user)
          result = helper.bootstrap_user
          expect(result[:agent][:is_insights_settings_enabled]).to be false
        end

        it 'sets insights settings to false when manage_insights_settings? is false' do
          allow(helper).to receive(:current_account).and_return(mock_account)
          allow(mock_account).to receive(:mee_insights_settings?).and_return(true)
          allow(helper).to receive(:current_user).and_return(mock_user)
          allow(mock_user).to receive(:manage_insights_settings?).and_return(false)
          result = helper.bootstrap_user
          expect(result[:agent][:is_insights_settings_enabled]).to be false
        end

        it 'sets insights settings to true when both flags are true' do
          allow(helper).to receive(:current_account).and_return(mock_account)
          allow(mock_account).to receive(:mee_insights_settings?).and_return(true)
          allow(helper).to receive(:current_user).and_return(mock_user)
          allow(mock_user).to receive(:manage_insights_settings?).and_return(true)
          result = helper.bootstrap_user
          expect(result[:agent][:is_insights_settings_enabled]).to be true
        end
      end
    end
  end

  describe '#action_state_attributes' do
    before do
      @account.make_current
      allow(Account).to receive(:current).and_return(@account)
    end

    context 'when no nodes have pre_check enabled' do
      before do
        allow(@account).to receive(:er_subflows?).and_return(false)
        allow(@account).to receive(:er_wf_loop_node?).and_return(false)
      end

      it 'returns empty string when no pre_checks pass' do
        result = helper.action_state_attributes
        expect(result.strip).to eq('')
      end
    end

    context 'when subflow node has pre_check enabled' do
      before do
        allow(@account).to receive(:er_subflows?).and_return(true)
        allow(@account).to receive(:business_object_feature?).and_return(true)
        allow(@account).to receive(:business_object_enabled?).and_return(true)
      end

      context 'and subflows_feature is enabled' do
        before do
          allow(@account).to receive(:subflows_feature?).and_return(true)
        end

        it 'does not include subflow-clone-disabled attribute' do
          result = helper.action_state_attributes
          expect(result).not_to include('data-subflow-clone-disabled=true')
        end
      end

      context 'and subflows_feature is disabled' do
        before do
          allow(@account).to receive(:subflows_feature?).and_return(false)
        end

        it 'includes subflow-clone-disabled attribute' do
          result = helper.action_state_attributes
          expect(result).to include('data-subflow-clone-disabled=true')
        end
      end
    end

    context 'when reader node has pre_check enabled' do
      before do
        allow(@account).to receive(:er_subflows?).and_return(true)
        allow(@account).to receive(:subflows_feature?).and_return(true)
      end

      context 'and both business_object features are enabled' do
        before do
          allow(@account).to receive(:business_object_feature?).and_return(true)
          allow(@account).to receive(:business_object_enabled?).and_return(true)
        end

        it 'does not include any reader disabled attributes' do
          result = helper.action_state_attributes
          expect(result).not_to include('data-reader-clone-disabled=true')
          expect(result).not_to include('data-reader-submit-disabled=true')
        end
      end

      context 'and business_object_feature is disabled but business_object_enabled is true' do
        before do
          allow(@account).to receive(:business_object_feature?).and_return(false)
          allow(@account).to receive(:business_object_enabled?).and_return(true)
        end

        it 'includes reader-clone-disabled but not reader-submit-disabled' do
          result = helper.action_state_attributes
          expect(result).to include('data-reader-clone-disabled=true')
          expect(result).not_to include('data-reader-submit-disabled=true')
        end
      end

      context 'and business_object_enabled is disabled but business_object_feature is true' do
        before do
          allow(@account).to receive(:business_object_feature?).and_return(true)
          allow(@account).to receive(:business_object_enabled?).and_return(false)
        end

        it 'includes reader-submit-disabled but not reader-clone-disabled' do
          result = helper.action_state_attributes
          expect(result).to include('data-reader-submit-disabled=true')
          expect(result).not_to include('data-reader-clone-disabled=true')
        end
      end

      context 'and both business_object features are disabled' do
        before do
          allow(@account).to receive(:business_object_feature?).and_return(false)
          allow(@account).to receive(:business_object_enabled?).and_return(false)
        end

        it 'includes both reader disabled attributes' do
          result = helper.action_state_attributes
          expect(result).to include('data-reader-clone-disabled=true')
          expect(result).to include('data-reader-submit-disabled=true')
        end
      end
    end

    context 'when loop node has pre_check enabled' do
      before do
        allow(@account).to receive(:er_wf_loop_node?).and_return(true)
        allow(@account).to receive(:er_subflows?).and_return(false)
      end

      context 'and loop_blocks_feature is enabled' do
        before do
          allow(@account).to receive(:loop_blocks_feature?).and_return(true)
        end

        it 'does not include loop-edit-disabled attribute' do
          result = helper.action_state_attributes
          expect(result).not_to include('data-loop-edit-disabled=true')
        end
      end

      context 'and loop_blocks_feature is disabled' do
        before do
          allow(@account).to receive(:loop_blocks_feature?).and_return(false)
        end

        it 'includes loop-edit-disabled attribute' do
          result = helper.action_state_attributes
          expect(result).to include('data-loop-edit-disabled=true')
        end
      end
    end

    context 'when all three nodes have pre_check enabled and all features disabled' do
      before do
        allow(@account).to receive(:er_subflows?).and_return(true)
        allow(@account).to receive(:er_wf_loop_node?).and_return(true)
        allow(@account).to receive(:subflows_feature?).and_return(false)
        allow(@account).to receive(:business_object_feature?).and_return(false)
        allow(@account).to receive(:business_object_enabled?).and_return(false)
        allow(@account).to receive(:loop_blocks_feature?).and_return(false)
      end

      it 'includes all disabled attributes separated by spaces' do
        result = helper.action_state_attributes
        expected_attributes = %w[data-subflow-clone-disabled=true data-reader-clone-disabled=true data-reader-submit-disabled=true data-loop-edit-disabled=true]

        expected_attributes.each do |attr|
          expect(result).to include(attr)
        end

        # Verify they are space-separated
        expect(result.split(' ').count).to eq(4)
      end
    end

    context 'when both nodes have pre_check enabled and all features disabled' do
      before do
        allow(@account).to receive(:er_subflows?).and_return(true)
        allow(@account).to receive(:er_wf_loop_node?).and_return(false)
        allow(@account).to receive(:subflows_feature?).and_return(false)
        allow(@account).to receive(:business_object_feature?).and_return(false)
        allow(@account).to receive(:business_object_enabled?).and_return(false)
      end

      it 'includes all disabled attributes separated by spaces' do
        result = helper.action_state_attributes
        expected_attributes = %w[data-subflow-clone-disabled=true data-reader-clone-disabled=true data-reader-submit-disabled=true]

        expected_attributes.each do |attr|
          expect(result).to include(attr)
        end

        # Verify they are space-separated
        expect(result.split(' ').count).to eq(3)
      end
    end

    context 'when only loop node has pre_check enabled' do
      before do
        allow(@account).to receive(:er_subflows?).and_return(false)
        allow(@account).to receive(:er_wf_loop_node?).and_return(true)
      end

      context 'and loop_blocks_feature is enabled' do
        before do
          allow(@account).to receive(:loop_blocks_feature?).and_return(true)
        end

        it 'returns empty string when no actions are disabled' do
          result = helper.action_state_attributes
          expect(result).to eq(' ')
        end
      end

      context 'and loop_blocks_feature is disabled' do
        before do
          allow(@account).to receive(:loop_blocks_feature?).and_return(false)
        end

        it 'includes only loop-edit-disabled attribute' do
          result = helper.action_state_attributes
          expect(result.strip).to eq('data-loop-edit-disabled=true')
        end
      end
    end

    context 'when loop and subflow nodes have pre_check enabled but reader does not' do
      before do
        allow(@account).to receive(:er_subflows?).and_return(true)
        allow(@account).to receive(:er_wf_loop_node?).and_return(true)
        allow(@account).to receive(:subflows_feature?).and_return(false)
        allow(@account).to receive(:loop_blocks_feature?).and_return(false)
      end

      it 'includes only subflow and loop disabled attributes' do
        result = helper.action_state_attributes
        expected_attributes = %w[data-subflow-clone-disabled=true data-loop-edit-disabled=true]

        expected_attributes.each do |attr|
          expect(result).to include(attr)
        end

        # Should not include reader attributes
        expect(result).not_to include('data-reader-clone-disabled=true')
        expect(result).not_to include('data-reader-submit-disabled=true')

        # Verify they are space-separated
        expect(result.split(' ').count).to eq(2)
      end
    end

    context 'edge case: when NODE_ACTION_RULES returns empty hash' do
      before do
        stub_const('ApplicationHelper::NODE_ACTION_RULES', -> { {} })
      end

      it 'returns empty string' do
        result = helper.action_state_attributes
        expect(result).to eq('')
      end
    end

    context 'edge case: when actions hash is empty' do
      before do
        empty_actions_rules = -> do
          {
            subflow: {
              pre_check: true,
              actions: {}
            }
          }.freeze
        end
        stub_const('ApplicationHelper::NODE_ACTION_RULES', empty_actions_rules)
      end

      it 'returns empty string' do
        result = helper.action_state_attributes
        expect(result).to eq('')
      end
    end
  end

  describe '#disabled?' do
    context 'when config has disabled key' do
      it 'returns the disabled value when true' do
        config = { disabled: true }
        expect(helper.send(:disabled?, config)).to be true
      end

      it 'returns the disabled value when false' do
        config = { disabled: false }
        expect(helper.send(:disabled?, config)).to be false
      end

      it 'returns the disabled value when nil' do
        config = { disabled: nil }
        expect(helper.send(:disabled?, config)).to be_nil
      end
    end

    context 'when config does not have disabled key' do
      it 'returns false for empty hash' do
        config = {}
        expect(helper.send(:disabled?, config)).to be false
      end

      it 'returns false for hash with other keys' do
        config = { other_key: 'value', another_key: true }
        expect(helper.send(:disabled?, config)).to be false
      end
    end

    context 'when config is nil' do
      it 'raises an error' do
        expect { helper.send(:disabled?, nil) }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#essentials_content_change' do
    let(:content) { 'some_content' }
    let(:elements) { { key: 'value' } }

    before do
      allow(helper).to receive(:current_account).and_return(@account)
    end

    context 'when account is ESM cloud type' do
      it 'returns essentials version of content with I18n' do
        ::Subscription::CloudTypes.set_current_as(:esm)
        expect(I18n).to receive(:t).with("#{content}_essentials", **elements).and_return('essentials content')
        result = helper.send(:essentials_content_change, content, elements)
        expect(result).to eq('essentials content')
      end
    end

    context 'when account is not ESM cloud type' do
      it 'returns regular version of content with I18n' do
        ::Subscription::CloudTypes.set_current_as(:itsm)
        expect(I18n).to receive(:t).with(content, **elements).and_return('regular content')
        result = helper.send(:essentials_content_change, content, elements)
        expect(result).to eq('regular content')
      end
    end
  end

  describe '#active_portal' do
    before do
      helper.extend(SubscriptionSystem)
      allow(helper).to receive(:current_account).and_return(@account)
      @account.make_current
      user = add_test_agent(@account)
      user.make_current
      allow_any_instance_of(Portal).to receive(:validate_cert_request_needed?).and_return(false)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    end

    let(:main_portal) { Account.current.main_portal }
    let(:dept) { Account.current.departments.create(name: Faker::Name.name, description: Faker::Lorem.characters(number: 50)) }
    let!(:current_portal) { Portal.create!({ name: Faker::Name.name, account_id: Account.current.id, portal_url: "#{Faker::Internet.domain_name}.com", department_id: dept.id }) }

    context 'when @current_portal is set' do
      before do
        helper.instance_variable_set(:@current_portal, current_portal)
      end

      it 'returns @current_portal' do
        expect(helper.active_portal).to eq(current_portal)
      end
    end

    context 'when @current_portal is not set' do
      before do
        helper.instance_variable_set(:@current_portal, nil)
      end

      it 'returns current_account.main_portal_from_cache' do
        expect(helper.active_portal).to eq(main_portal)
      end
    end
  end

  describe '#requester_placeholders' do
    it 'includes field_type in requester placeholders' do
      # Test the ApplicationHelper method that takes (association_name, basic_info, additional_info)
      helper_obj = Object.new.extend(ApplicationHelper)
      allow(helper_obj).to receive(:current_account).and_return(@account)
      result = helper_obj.send(:requester_placeholders, 'ticket', true, true)
      expect(result.first[4]).to eq({ field_type: 'text' })
      expect(result.last[4]).to eq({ field_type: 'text' })
    end
  end

  describe '#requested_for_placeholders' do
    it 'includes field_type in requested_for placeholders' do
      helper_obj = Object.new.extend(ApplicationHelper)
      result = helper_obj.send(:requested_for_placeholders, 'ticket', true, true)
      expect(result.first[4]).to eq({ field_type: 'text' })
      expect(result.last[4]).to eq({ field_type: 'text' })
    end
  end

  describe '#sr_field_placeholders' do
    it 'includes field_type in service request field placeholders' do
      result = ApplicationHelper.sr_field_placeholders
      expect(result.first[4]).to eq({ field_type: 'text' })
      expect(result.last[4]).to eq({ field_type: 'text' })
    end
  end

  describe '#add_due_by_time_placeholder' do
    it 'includes field_type in due_by_time placeholder' do
      helper_obj = Object.new.extend(ApplicationHelper)
      result = helper_obj.send(:add_due_by_time_placeholder, true)
      expect(result[4]).to eq({ nested: [['{{ticket.due_by_time_iso}}', I18n.t('custom_reports.ticket.field.due_by_time_iso'), '', 'ticket_due_by_time_iso', { field_type: 'text' }]], field_type: 'text' })
    end
  end

  describe '#construct_module_search' do
    it 'returns search modules including solutions and contacts' do
      helper_obj = Object.new.extend(ApplicationHelper)
      allow(helper_obj).to receive(:current_account).and_return(account)
      allow(helper_obj).to receive(:privilege?).and_return(true)
      allow(account).to receive(:features_included?).and_return(false)
      allow(account).to receive(:ham_enabled?).and_return(false)
      allow(account).to receive(:fr_pm_enabled?).and_return(false)
      allow(account).to receive(:fs_or_fr_project_enabled?).and_return(false)

      result = helper_obj.send(:construct_module_search)

      expect(result).to be_an(Array)
      urls = result.map { |m| m[:url] }.compact
      expect(urls.any? { |u| u.include?('tickets') || u.include?('solutions') }).to be true
    end

    it 'includes config_items when ham_enabled? is true' do
      helper_obj = Object.new.extend(ApplicationHelper)
      allow(helper_obj).to receive(:current_account).and_return(account)
      allow(helper_obj).to receive(:privilege?).and_return(true)
      allow(account).to receive(:features_included?).and_return(false)
      allow(account).to receive(:ham_enabled?).and_return(true)
      allow(account).to receive(:fr_pm_enabled?).and_return(false)
      allow(account).to receive(:fs_or_fr_project_enabled?).and_return(false)
      result = helper_obj.send(:construct_module_search)
      expect(result.any? { |m| m[:url]&.include?('config_items') }).to be true
    end
  end

  describe '#solution_article_new_or_edit_path?' do
    let(:request) { double('Request', path: path) }

    before do
      allow(helper).to receive(:request).and_return(request)
    end

    context 'when path is the new article page' do
      let(:path) { '/a/solutions/articles/new' }

      it 'returns true' do
        expect(helper.send(:solution_article_new_or_edit_path?)).to be true
      end
    end

    context 'when path includes a prefix before new article' do
      let(:path) { '/workspace/a/solutions/articles/new' }

      it 'returns true' do
        expect(helper.send(:solution_article_new_or_edit_path?)).to be true
      end
    end

    context 'when path is the edit article page' do
      let(:path) { '/a/solutions/articles/21014149495/edit' }

      it 'returns true' do
        expect(helper.send(:solution_article_new_or_edit_path?)).to be true
      end
    end

    context 'when path is the article show page' do
      let(:path) { '/a/solutions/articles/123' }

      it 'returns false' do
        expect(helper.send(:solution_article_new_or_edit_path?)).to be false
      end
    end

    context 'when path is unrelated' do
      let(:path) { '/a/tickets/1' }

      it 'returns false' do
        expect(helper.send(:solution_article_new_or_edit_path?)).to be false
      end
    end
  end

  describe '#kbase_modern_rte_enabled_page?' do
    let(:request) { double('Request', path: path) }
    let(:account) { double('Account', emb_modern_text_editor?: rte_flag) }
    let(:ember) { true }
    let(:rte_flag) { true }
    let(:path) { '/a/solutions/articles/new' }

    before do
      allow(helper).to receive(:request).and_return(request)
      allow(helper).to receive(:ember_page?).and_return(ember)
      allow(helper).to receive(:current_account).and_return(account)
    end

    context 'when ember page, modern text editor, and new article path' do
      it 'returns true' do
        expect(helper.send(:kbase_modern_rte_enabled_page?)).to be true
      end
    end

    context 'when ember page, modern text editor, and edit article path' do
      let(:path) { '/a/solutions/articles/21014149495/edit' }

      it 'returns true' do
        expect(helper.send(:kbase_modern_rte_enabled_page?)).to be true
      end
    end

    context 'when not an ember page' do
      let(:ember) { false }

      it 'is falsey' do
        expect(helper.send(:kbase_modern_rte_enabled_page?)).to be_falsey
      end
    end

    context 'when emb_modern_text_editor? is false' do
      let(:rte_flag) { false }

      it 'is falsey' do
        expect(helper.send(:kbase_modern_rte_enabled_page?)).to be_falsey
      end
    end

    context 'when current_account is nil' do
      before do
        allow(helper).to receive(:current_account).and_return(nil)
      end

      it 'is falsey' do
        expect(helper.send(:kbase_modern_rte_enabled_page?)).to be_falsey
      end
    end

    context 'when path is not new or edit article' do
      let(:path) { '/a/solutions/articles/123' }

      it 'is falsey' do
        expect(helper.send(:kbase_modern_rte_enabled_page?)).to be_falsey
      end
    end
  end

  describe '#should_module_preload_react_entry?' do
    let(:request) { double('Request', path: path) }
    let(:path) { '/a/tickets/1' }
    let(:lnb_flag) { false }
    let(:account) { double('Account', emb_modern_text_editor?: false, emb_lnb_customisation?: lnb_flag) }
    let(:react_page_flag) { false }
    let(:ember_flag) { false }

    before do
      helper.instance_variable_set(:@is_react_page, react_page_flag)
      helper.instance_variable_set(:@is_ember_page, ember_flag)
      allow(helper).to receive(:request).and_return(request)
      allow(helper).to receive(:current_account).and_return(account)
    end

    context 'when react_page? is true' do
      let(:react_page_flag) { true }

      it 'returns true' do
        expect(helper.should_module_preload_react_entry?).to be true
      end
    end

    context 'when kbase modern RTE page (ember, modern editor, new article path)' do
      let(:ember_flag) { true }
      let(:path) { '/a/solutions/articles/new' }
      let(:account) { double('Account', emb_modern_text_editor?: true, emb_lnb_customisation?: false) }

      it 'returns true' do
        expect(helper.should_module_preload_react_entry?).to be true
      end
    end

    context 'when current_account emb_lnb_customisation? is true' do
      let(:lnb_flag) { true }

      it 'returns true' do
        expect(helper.should_module_preload_react_entry?).to be true
      end
    end

    context 'when none of react page, kbase modern RTE, nor LNB customisation apply' do
      it 'returns false' do
        expect(helper.should_module_preload_react_entry?).to be false
      end
    end

    context 'when current_account is nil' do
      before do
        allow(helper).to receive(:current_account).and_return(nil)
      end

      it 'is falsey' do
        expect(helper.should_module_preload_react_entry?).to be_falsey
      end
    end
  end

  describe '#user_pilot_company_attributes_sent?' do
    let(:account_id) { account.id }
    let(:redis_key) { "USER_PILOT_COMPANY_ATTRIBUTES:#{account_id}" }

    before do
      allow(helper).to receive(:current_account).and_return(account)
      stub_const('Redis::RedisKeys::USER_PILOT_COMPANY_ATTRIBUTES',
                 'USER_PILOT_COMPANY_ATTRIBUTES:%{account_id}')
    end

    context 'when the Redis key holds a value' do
      before { allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('true') }

      it 'returns true' do
        expect(helper.user_pilot_company_attributes_sent?).to be(true)
      end
    end

    context 'when the Redis key is absent (nil)' do
      before { allow(BaseRedis).to receive(:get_key).with(redis_key).and_return(nil) }

      it 'returns false' do
        expect(helper.user_pilot_company_attributes_sent?).to be(false)
      end
    end

    context 'when the Redis key is an empty string' do
      before { allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('') }

      it 'returns false' do
        expect(helper.user_pilot_company_attributes_sent?).to be(false)
      end
    end

    it 'looks up the key scoped to the current account id' do
      expect(BaseRedis).to receive(:get_key)
        .with("USER_PILOT_COMPANY_ATTRIBUTES:#{account_id}")
        .and_return('true')
      helper.user_pilot_company_attributes_sent?
    end
  end

  describe '#set_user_pilot_company_attributes_sent' do
    let(:account_id) { account.id }
    let(:redis_key) { "USER_PILOT_COMPANY_ATTRIBUTES:#{account_id}" }

    before do
      allow(helper).to receive(:current_account).and_return(account)
      stub_const('Redis::RedisKeys::USER_PILOT_COMPANY_ATTRIBUTES',
                 'USER_PILOT_COMPANY_ATTRIBUTES:%{account_id}')
    end

    it 'writes true to the account-scoped Redis key with a 1-day TTL' do
      expect(BaseRedis).to receive(:set_key_and_expiry)
        .with(redis_key, true, 1.day.to_i)
      helper.set_user_pilot_company_attributes_sent
    end

    it 'scopes the Redis key to the current account id' do
      expect(BaseRedis).to receive(:set_key_and_expiry)
        .with("USER_PILOT_COMPANY_ATTRIBUTES:#{account_id}", true, anything)
      helper.set_user_pilot_company_attributes_sent
    end
  end

  describe '#ask_geo_limitation_consent' do
    let(:current_user) { double('User') }

    before do
      allow(helper).to receive(:current_account).and_return(account)
      allow(helper).to receive(:current_user).and_return(current_user)

      # Default: all conditions satisfied
      allow(account).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
      allow(account).to receive(:freddy_copilot_addon?).and_return(true)
      allow(current_user).to receive(:privilege?).with(:admin_tasks).and_return(true)
      allow(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(true)
      allow(FreddyConfigs).to receive(:geo_limitation_consent?).and_return(false)
      allow(FreddyConfigs).to receive(:sts_onboarded?).and_return(false)
    end

    context 'when all conditions are met' do
      it 'returns true' do
        expect(helper.ask_geo_limitation_consent).to be(true)
      end
    end

    context 'when ai_copilot_sts_geo_slider? is false' do
      before { allow(account).to receive(:ai_copilot_sts_geo_slider?).and_return(false) }

      it 'returns false' do
        expect(helper.ask_geo_limitation_consent).to be(false)
      end
    end

    context 'when freddy_copilot_addon? is false' do
      before { allow(account).to receive(:freddy_copilot_addon?).and_return(false) }

      it 'returns false' do
        expect(helper.ask_geo_limitation_consent).to be(false)
      end
    end

    context 'when the current user does not have :admin_tasks privilege' do
      before { allow(current_user).to receive(:privilege?).with(:admin_tasks).and_return(false) }

      it 'returns false' do
        expect(helper.ask_geo_limitation_consent).to be(false)
      end
    end

    context 'when similar_incident_suggester is disabled' do
      before { allow(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(false) }

      it 'returns false' do
        expect(helper.ask_geo_limitation_consent).to be(false)
      end
    end

    context 'when geo_limitation_consent has already been given' do
      before { allow(FreddyConfigs).to receive(:geo_limitation_consent?).and_return(true) }

      it 'returns false' do
        expect(helper.ask_geo_limitation_consent).to be(false)
      end
    end

    context 'when sts is already onboarded' do
      before { allow(FreddyConfigs).to receive(:sts_onboarded?).and_return(true) }

      it 'returns false' do
        expect(helper.ask_geo_limitation_consent).to be(false)
      end
    end
  end
end
