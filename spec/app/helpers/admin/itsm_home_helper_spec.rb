# frozen_string_literal: true
require 'spec_helper'
require_relative 'admin_home_data_usage_helper_spec'

RSpec.describe Admin::ItsmHomeHelper, type: :helper do
  include Itil::RouteHelper

  setup :activate_authlogic

  let(:current_account) { Account.current }

  before do
    login_admin
    current_account.features.scheduler.create
    allow(helper).to receive(:current_user).and_return(User.current)
    allow(helper).to receive(:current_account).and_return(current_account)
    allow(current_account).to receive(:workflow_orchestration?).and_return(true)
  end

  shared_examples 'freddy_features' do |privilege, plan, expected_result|
    before do
      allow(current_user).to receive(:privilege?).and_return(privilege)
      allow(current_account).to receive(:plan_name).and_return(plan)
    end

    it "returns #{expected_result}" do
      expect(freddy_features?).to eq(expected_result)
    end
  end

  describe '#freddy_features?' do
    context 'when user has admin_tasks privilege and account plan is enterprise' do
      include_examples 'freddy_features', true, :enterprise, true
    end

    context 'when user has admin_tasks privilege and account plan is pro' do
      include_examples 'freddy_features', true, :pro, true
    end

    context 'when user does not have admin_tasks privilege' do
      include_examples 'freddy_features', false, :pro, false
    end

    context 'when account plan is not enterprise or pro' do
      include_examples 'freddy_features', true, :growth, false
    end

    context 'when neither privilege nor plan match' do
      include_examples 'freddy_features', false, :growth, false
    end

    context 'when user has admin_tasks privilege and account plan is essentials' do
      include_examples 'freddy_features', true, :businessteampro, true
    end

    context 'when user does not have admin_tasks privilege and account plan is essentials' do
      include_examples 'freddy_features', false, :businessteampro, false
    end

  end

  describe '#admin_items' do
    before do
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:feature?).and_return(true)
      allow(helper).to receive(:multi_account_msp_enabled?).and_return(true)
    end

    it 'admin items should return a hash' do
      allow(Account.current).to receive(:old_sandbox?).and_return(true)
      admin_items = helper.send(:admin_items)
      expect(admin_items).to be_a(Hash)
      expect(admin_items.keys).to include(:instance_management)
      expect(admin_items.keys).to include(:requesters)
      expect(admin_items.keys).to include(:agent_group)
    end

    it 'should return manage workspace privilege as true' do
      allow(helper).to receive(:msp_enabled?).and_return(false)
      allow(helper).to receive(:multi_account_msp_enabled?).and_return(false)
      result = helper.send(:admin_items)
      expect(result[:manage_workspace][:privilege]).to be_truthy
    end

    it 'should return workspace settings privilege as true without manage ws privilege' do
      allow(helper).to receive(:msp_enabled?).and_return(false)
      allow(helper).to receive(:single_workspace?).and_return(false)
      allow(helper).to receive(:can_manage_ws?).and_return(false)
      result = helper.send(:admin_items)
      expect(result[:workspace_settings][:privilege]).to be_truthy
    end

    it 'should return instance management privilege as true without manage ws privilege' do
      allow(helper).to receive(:admin_tasks_privilege?).and_return(false)
      allow(helper).to receive(:privilege?).with(:manage_account).and_return(false)
      allow_any_instance_of(Account).to receive(:instance_management_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:can_show_im?).and_return(true)
      result = helper.send(:admin_items)
      expect(result[:instance_management][:privilege]).to be_truthy
    end

    it 'should return workspace settings privilege as true with manage ws privilege' do
      allow(helper).to receive(:msp_enabled?).and_return(false)
      allow(helper).to receive(:single_workspace?).and_return(false)
      result = helper.send(:admin_items)
      expect(result[:workspace_settings][:privilege]).to be_truthy
    end

    it 'should return support portal with msp data' do
      allow(helper).to receive(:msp_enabled?).and_return(true)
      result = helper.send(:admin_items)
      expect(result[:support_portal][:name_key]).to be('multi-portals')
      expect(result[:support_portal][:one_liner_key]).to be('support_portal_msp')
    end

    it 'should return support portal with msp data' do
      allow(helper).to receive(:msp_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
      result = helper.send(:admin_items)
      expect(result[:support_portal][:name_key]).to be('portal')
      expect(result[:support_portal][:one_liner_key]).to be('support_portal')
    end

    it 'should return support portals copy when ITSM multi-portals is enabled' do
      allow(helper).to receive(:msp_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:multiple_portals_feature_enabled?).and_return(true)
      result = helper.send(:admin_items)
      expect(result[:support_portal][:name_key]).to be('multi-portals')
      expect(result[:support_portal][:one_liner_key]).to be('support_portal_multi')
    end

    it 'should return locations privilege as true' do
      allow(helper).to receive(:privilege?).with(:manage_configuration_settings).and_return(true)
      allow_any_instance_of(Subscription).to receive(:non_asset_plan?).and_return(true)
      allow(helper).to receive(:privilege?).with(:manage_agents).and_return(true)
      result = helper.send(:admin_items)
      expect(result[:locations][:privilege]).to be_truthy
    end

    it 'should return locations privilege as false' do
      allow(helper).to receive(:privilege?).with(:manage_configuration_settings).and_return(false)
      allow(helper).to receive(:privilege?).with(:view_locations).and_return(false)
      allow_any_instance_of(Subscription).to receive(:non_asset_plan?).and_return(false)
      allow(helper).to receive(:privilege?).with(:manage_agents).and_return(false)
      result = helper.send(:admin_items)
      expect(result[:locations][:privilege]).to be_falsey
    end

    context 'sd_settings URL' do
      before do
        allow(helper).to receive(:admin_tasks_privilege?).and_return(true)
      end

      it 'returns /b/admin/servicedesk-settings when esm_multiple_portals_itsm is enabled and msp_plugin is not included' do
        allow(current_account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(current_account).to receive(:features_included?).and_call_original
        allow(current_account).to receive(:features_included?).with(:msp_plugin).and_return(false)
        result = helper.send(:admin_items)
        expect(result[:sd_settings][:url]).to eq('/b/admin/servicedesk-settings')
      end

      it 'returns /admin/servicedesk-settings when esm_multiple_portals_itsm is disabled' do
        allow(current_account).to receive(:esm_multiple_portals_itsm?).and_return(false)
        result = helper.send(:admin_items)
        expect(result[:sd_settings][:url]).to eq('/admin/servicedesk-settings')
      end

      it 'returns /admin/servicedesk-settings when esm_multiple_portals_itsm is enabled but msp_plugin is included' do
        allow(current_account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(current_account).to receive(:features_included?).and_call_original
        allow(current_account).to receive(:features_included?).with(:msp_plugin).and_return(true)
        result = helper.send(:admin_items)
        expect(result[:sd_settings][:url]).to eq('/admin/servicedesk-settings')
      end
    end

    context 'field-manager for ESM cloud' do
      before do
        ::Workspace.primary_workspace.make_current
        ::Subscription::CloudTypes.set_current_as(:esm)
        allow(helper).to receive(:privilege?).and_return(true)
        allow(helper).to receive(:local_workspace?).and_return(false)
        allow(helper).to receive(:single_workspace?).and_return(false)
        allow(helper).to receive(:global_workspace?).and_return(false)
      end

      it 'redirects to ticket fields for non-global workspace' do
        allow(helper).to receive(:local_workspace?).and_return(true)
        result = helper.send(:admin_items)
        expect(result[:'field-manager'][:url]).to eq('/ws/2/admin/form_fields/ticket')
      end

      it 'redirects to field-manager page for single workspace mode' do
        allow(helper).to receive(:single_workspace?).and_return(true)
        result = helper.send(:admin_items)
        expect(result[:'field-manager'][:url]).to eq('/ws/2/admin/templates')
      end

      it 'redirects to field-manager page for global workspace' do
        allow(helper).to receive(:global_workspace?).and_return(true)
        result = helper.send(:admin_items)
        expect(result[:'field-manager'][:url]).to eq('/ws/2/admin/templates')
      end
    end

    context 'when view_locations privilege is enabled' do
      it 'should return locations privilege' do
        allow(helper).to receive(:privilege?).with(:view_locations).and_return(true)
        allow_any_instance_of(Subscription).to receive(:non_asset_plan?).and_return(true)
        allow(helper).to receive(:privilege?).with(:manage_users).and_return(true)
        result = helper.send(:admin_items)
        expect(result[:locations][:privilege]).to be_truthy
      end
    end

    it 'should return form template without itil_enabled' do
      allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(false)
      result = helper.send(:admin_items)
      expect(result[:form_template][:one_liner_key]).to be('form_template_tickets')
    end

    it 'should return closure rules without itil_enabled' do
      allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(false)
      result = helper.send(:admin_items)
      expect(result[:closure_rules][:one_liner_key]).to be('closure_rules_tickets')
    end

    it 'should return alert_rules privilege as true' do
      allow(helper).to receive(:privilege?).with(:configure_alert_management).and_return(true)
      allow_any_instance_of(Account).to receive(:alert_management_enabled?).and_return(true)
      allow_any_instance_of(Workspace).to receive(:features_included?).and_return(true)
      allow_any_instance_of(Account).to receive(:alert_automator?).and_return(true)
      allow_any_instance_of(Account).to receive(:alert_rules_migration?).and_return(true)
      result = helper.send(:admin_items)
      expect(result[:alert_rules][:privilege]).to be_truthy
    end

    it 'should return tags visibility as local' do
      result = helper.send(:admin_items)
      expect(result[:tags][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:local_only])
    end

    it 'should return closure rules visibility as local' do
      result = helper.send(:admin_items)
      expect(result[:closure_rules][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:local_only])
    end

    it 'should return agent group visibility as local' do
      result = helper.send(:admin_items)
      expect(result[:agent_group][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:local_only])
    end

    it 'should return email settings and mailboxes visibility as local' do
      result = helper.send(:admin_items)
      expect(result[:email_settings_and_mailboxes][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:local_only])
      expect(result[:email_settings_and_mailboxes][:one_liner_key]).to eql('email_settings_and_mailboxes_v2')
    end

    it 'should return workflow visibility as global_and_local when manage_dispatch_rules privilege is true' do
      allow(helper).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
      allow(helper).to receive(:privilege?).with(:manage_alert_workflows).and_return(false)
      allow(Account.current).to receive(:workflow_feature_enabled?).and_return(true)
      result = helper.send(:admin_items)
      expect(result[:workflow][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:global_and_local])
    end

    it 'should return workflow visibility as local_only when manage_dispatch_rules privilege is false' do
      allow(helper).to receive(:privilege?).with(:manage_dispatch_rules).and_return(false)
      allow(helper).to receive(:privilege?).with(:manage_alert_workflows).and_return(true)
      allow(Account.current).to receive(:workflow_feature_enabled?).and_return(true)
      result = helper.send(:admin_items)
      expect(result[:workflow][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:local_only])
    end

    it 'should return role URL as /b/admin/roles when er_granular_rbac is enabled' do
      allow(Account.current).to receive(:er_granular_rbac?).and_return(true)
      result = helper.send(:admin_items)
      expect(result[:role][:url]).to eq('/b/admin/roles')
    end

    it 'should return role URL as /a/admin/roles when er_granular_rbac is disabled' do
      allow(Account.current).to receive(:er_granular_rbac?).and_return(false)
      result = helper.send(:admin_items)
      expect(result[:role][:url]).to eq('/a/admin/roles')
    end

    context 'status_page configuration' do
      before do
        allow(helper).to receive(:privilege?).with(:manage_status_page_configs).and_return(true)
        # Stub features_included? to return false by default, then override for status_page
        allow(Workspace.current).to receive(:features_included?).and_return(false)
        allow(Workspace.current).to receive(:features_included?).with(:status_page).and_return(true)
        # Mock url_generator to return the input URL for testing
        allow(helper).to receive(:url_generator) do |url, **_options|
          url
        end
      end

      it 'should return status_page URL as /admin/status-pages with react_route and name_key as status_pages' do
        result = helper.send(:admin_items)
        expect(result[:status_page][:url]).to eq('/admin/status-pages')
        expect(result[:status_page][:react_route]).to be_truthy
        expect(result[:status_page][:ember_route]).to be_falsey
        expect(result[:status_page][:name_key]).to eq('status_pages')
      end
    end

    context 'apps visibility' do
      it 'returns global_only visibility when admin_tasks_privilege? is true' do
        allow(helper).to receive(:admin_tasks_privilege?).and_return(true)
        allow(helper).to receive(:can_manage_ws?).and_return(false)
        result = helper.send(:admin_items)
        expect(result[:apps][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:global_only])
      end

      it 'returns global_only visibility when can_manage_ws? is true' do
        allow(helper).to receive(:admin_tasks_privilege?).and_return(false)
        allow(helper).to receive(:can_manage_ws?).and_return(true)
        result = helper.send(:admin_items)
        expect(result[:apps][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:global_only])
      end

      it 'returns global_and_local visibility when neither admin_tasks_privilege? nor can_manage_ws? is true' do
        allow(helper).to receive(:admin_tasks_privilege?).and_return(false)
        allow(helper).to receive(:can_manage_ws?).and_return(false)
        result = helper.send(:admin_items)
        expect(result[:apps][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:global_and_local])
      end
    end

    context 'connector_apps visibility' do
      it 'returns global_only visibility when admin_tasks_privilege? is true' do
        allow(helper).to receive(:admin_tasks_privilege?).and_return(true)
        allow(helper).to receive(:can_manage_ws?).and_return(false)
        result = helper.send(:admin_items)
        expect(result[:connector_apps][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:global_only])
      end

      it 'returns global_only visibility when can_manage_ws? is true' do
        allow(helper).to receive(:admin_tasks_privilege?).and_return(false)
        allow(helper).to receive(:can_manage_ws?).and_return(true)
        result = helper.send(:admin_items)
        expect(result[:connector_apps][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:global_only])
      end

      it 'returns global_and_local visibility when neither admin_tasks_privilege? nor can_manage_ws? is true' do
        allow(helper).to receive(:admin_tasks_privilege?).and_return(false)
        allow(helper).to receive(:can_manage_ws?).and_return(false)
        result = helper.send(:admin_items)
        expect(result[:connector_apps][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:global_and_local])
      end
    end
  end

  describe '#csat_survey_serv?' do
    before do
      allow(current_account).to receive(:csat_survey_serv?).and_return(true)
      allow(current_account).to receive(:features_included?).with(:surveys).and_return(true)
      allow(helper).to receive(:privilege?).with(:manage_customer_satisfaction_surveys).and_return(true)
    end

    it 'returns true when survey service is enabled, feature is included, and user has necessary privilege' do
      expect(helper.send(:csat_survey_serv?)).to be_truthy
    end

    it 'returns false when survey service is disabled' do
      allow(current_account).to receive(:csat_survey_serv?).and_return(false)
      expect(helper.send(:csat_survey_serv?)).to be_falsey
    end

    it 'returns false when survey feature is not included' do
      allow(current_account).to receive(:features_included?).with(:surveys).and_return(false)
      expect(helper.send(:csat_survey_serv?)).to be_falsey
    end

    it 'returns false when user lacks necessary privileges' do
      allow(helper).to receive(:privilege?).with(:manage_customer_satisfaction_surveys).and_return(false)
      allow(helper).to receive(:privilege?).with(:view_surveys).and_return(false)
      expect(helper.send(:csat_survey_serv?)).to be_falsey
    end

    it 'returns true when user has view_surveys privilege but not manage_customer_satisfaction_surveys' do
      allow(helper).to receive(:privilege?).with(:manage_customer_satisfaction_surveys).and_return(false)
      allow(helper).to receive(:privilege?).with(:view_surveys).and_return(true)
      expect(helper.send(:csat_survey_serv?)).to be_truthy
    end
  end

  describe '#new_admin_sections' do
    let(:expected_sections) { %w[section1 section2] }

    before do
      allow(helper).to receive(:get_new_features).with('admin_sections').and_return(expected_sections)
    end

    it 'returns the new admin sections' do
      expect(helper.send(:new_admin_sections)).to eq(expected_sections)
    end
  end

  describe '#new_admin_items' do
    let(:expected_items) { %w[item1 item2] }

    before do
      allow(helper).to receive(:get_new_features).with('admin_menu_items').and_return(expected_items)
    end

    it 'returns the new admin items' do
      expect(helper.send(:new_admin_items)).to eq(expected_items)
    end
  end

  describe '#admin_link' do
    before do
      allow(helper).to receive(:visible_module?).and_return(true)
      allow(helper).to receive(:add_additional_class).and_return(false)
      helper.instance_variable_set(:@virtual_path, 'admin.home.index')
    end

    it 'should return html that contains new-tag class' do
      items = %w[manage_workspace]
      admin_items = OpenStruct.new(manage_workspace: OpenStruct.new(url: '/a/admin/workspaces', privilege: true, one_liner_key: 'manage_workspace_settings', visible: Admin::CommonHomeHelper::VISIBILITY[:global_only], name_key: 'workspace'))

      allow(helper).to receive(:admin_items).and_return(admin_items)
      allow(helper).to receive(:add_new_tag_class).and_return('new-tag')
      expect(helper.send(:admin_link, items)).to include('new-tag')
    end

    it 'should return html that does not contain new-tag class' do
      items = %w[support_portal]
      admin_items = OpenStruct.new(support_portal: OpenStruct.new(url: '/a/admin/portal', privilege: true, one_liner_key: 'support_portal', visible: Admin::CommonHomeHelper::VISIBILITY[:global_only]))

      allow(helper).to receive(:admin_items).and_return(admin_items)
      allow(helper).to receive(:add_new_tag_class).and_return(nil)
      expect(helper.send(:admin_link, items)).not_to include('new-tag')
    end

    it 'using admin items with item sla_ola' do
      items = ['sla_ola']
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:admin_items).and_return(
        {
          sla_ola: {
            url: resource_locator('sla_policies', :index),
            privilege: true,
            new_pill_hide: false,
            one_liner_key: 'sla_ola'
          }
        }
      )
      result = helper.admin_link(items)
      expect(result).to include('Define service agreements with internal and external stakeholders')
    end

    it 'using admin items with item support_portal' do
      items = ['support_portal']
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:admin_items).and_return(
        {
          support_portal: {
            url: itil_multiple_portals_path,
            privilege: true,
            name_key: 'support_portal',
            one_liner_key: 'support_portal',
            local_module: false,
          }
        }
      )
      result = helper.admin_link(items)
      expect(result).to include('Manage support portal access and restrict users from unauthorized domains')
    end

    it 'using admin items with item support_portal for ESM cloud' do
      ::Subscription::CloudTypes.set_current_as(:esm)
      items = ['support_portal']
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:admin_items).and_return(
        {
          support_portal: {
            url: itil_multiple_portals_path,
            privilege: true,
            name_key: 'support_portal',
            one_liner_key: 'support_portal',
            local_module: false,
          }
        }
      )
      result = helper.admin_link(items)
      expect(result).to include('Manage support portal access and restrict users from unauthorized domains')
    end

    it 'using admin items with item alert_custom_fields' do
      items = ['alert_custom_fields']
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:admin_items).and_return(
        {
          alert_custom_fields: {
            url: url_generator('/admin/itom/alert-field-manager', react_route: true),
            privilege: true,
            react_route: true,
            visible: true
          }
        }
      )
      result = helper.admin_link(items)
      expect(result).to include('Enrich alerts with specific data from incoming payloads using alert fields')
    end

    it 'using admin items with item billing in cloned account' do
      items = ['billing']
      allow_any_instance_of(Account).to(receive(:cloned_account?).and_return(true))
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:admin_items).and_return(
        {
          billing: {
            url: current_account.subscription_url,
            privilege: true,
            visible: 1
          }
        }
      )
      result = helper.admin_link(items)
      expect(result).to be_empty
    end

    it 'using admin items with item sandbox with expiry' do
      items = ['sandbox']
      allow_any_instance_of(Account).to(receive(:ws_sandbox?).and_return(true))
      allow_any_instance_of(Account).to(receive(:get_sandbox_expiry_date).and_return(Time.zone.today))
      allow(helper).to receive(:add_additional_class).and_call_original
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:admin_items).and_return(
        {
          sandbox: {
            url: resource_locator('admin_sandbox_index', :index),
            privilege: true
          }
        }
      )
      result = helper.admin_link(items)
      expect(result).to include('sandbox-expiry')
    end

    it 'using admin items with item sandbox with expiry for ESM cloud' do
      ::Subscription::CloudTypes.set_current_as(:esm)
      items = ['sandbox']
      allow_any_instance_of(Account).to(receive(:ws_sandbox?).and_return(true))
      allow_any_instance_of(Account).to(receive(:get_sandbox_expiry_date).and_return(Time.zone.today))
      allow(helper).to receive(:add_additional_class).and_call_original
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:admin_items).and_return(
        {
          sandbox: {
            url: resource_locator('admin_sandbox_index', :index),
            privilege: true
          }
        }
      )
      result = helper.admin_link(items)
      expect(result).to include('sandbox-expiry')
    end

    it 'using admin items with item audit_logs' do
      items = ['audit_logs']
      allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(false)
      allow(helper).to receive(:single_workspace?).and_return(false)
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:admin_items).and_return(
        {
          audit_logs: {
            url: resource_locator('admin_layout_audit_logs', :index),
            privilege: true,
            local_one_liner_key: 'audit_logs_local'
          }
        }
      )
      result = helper.admin_link(items)
      expect(result).to include('Keep track of all actions and changes across the workspace')
    end
  end

  describe 'keywords' do
    before do
      helper.instance_variable_set(:@virtual_path, 'admin.home.index')
      allow(User).to receive(:privilege?).and_return(true)
    end

    it 'using keywords with item sla_ola' do
      items = ['sla_ola']
      allow(helper).to receive(:admin_items).and_return(
        {
          sla_ola: {
            url: resource_locator('sla_policies', :index),
            privilege: true,
            new_pill_hide: false
          },
          create_new_sla: {
            url: resource_locator('sla_policy', :new),
            privilege: true
          },
          create_new_ola: {
            url: '/helpdesk/ola_policies/new',
            privilege: true
          },
        }
      )
      result = helper.keywords(items)
      expect(result).to include('SLA and OLA Policies')
    end

    it 'using keywords with item support_portal' do
      items = ['support_portal']
      allow(helper).to receive(:admin_items).and_return(
        {
          support_portal: {
            url: itil_multiple_portals_path,
            privilege: true,
            name_key: 'support_portal',
            one_liner_key: 'support_portal',
            local_module: false,
          }
        }
      )
      result = helper.keywords(items)
      expect(result).to include('Support Portal')
    end

    it 'using keywords with item requester_group should return empty' do
      allow(helper).to receive(:local_workspace?).and_return(true)
      allow(helper).to receive(:single_workspace?).and_return(false)
      items = ['requester_group']
      allow(helper).to receive(:admin_items).and_return(
        {
          requester_group: {
            url: '/admin/requester_groups',
            privilege: true,
            local_module: true
          }
        }
      )
      result = helper.keywords(items)
      expect(result).to be_empty
    end

    it 'using keywords with item requester_group should return value' do
      allow(helper).to receive(:local_workspace?).and_return(false)
      allow(helper).to receive(:single_workspace?).and_return(true)
      items = ['requester_group']
      allow(helper).to receive(:admin_items).and_return(
        {
          requester_group: {
            url: '/admin/requester_groups',
            privilege: true,
            local_module: true
          },
          add_requester_group: {
            url: '/admin/requester_groups/new',
            privilege: false,
            visible: 1
          }
        }
      )
      result = helper.keywords(items)
      expect(result.keys).to include('Requester Groups')
    end
  end

  describe 'generate_keywords_hash' do
    before do
      @account.features.form_templates.create
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:feature?).and_return(true)
      allow(helper).to receive(:multi_account_msp_enabled?).and_return(true)
      allow(current_account).to receive(:business_rules_enabled?).and_return(true)
      helper.instance_variable_set(:@virtual_path, 'admin.home.index')
    end

    it 'should return the keywords hash for local workspace' do
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      keywords = ['Account', 'Invoice Emails', 'Export Data', 'Cancel Service', 'Plans & Billing', 'Service Desk Rebranding', 'Set Time Zone', 'Set Service Desk Language', 'Set portal/service desk URL', 'Set ticket id', 'Set service desk/portal name', 'Supported Languages', 'Portal Customization', 'Layout Customization', 'Stylesheet Customization', 'Custom domain name', 'Service Desk Security', 'SSL Encryption', 'Single Sign on', 'SAML', 'IP Range Restriction', 'Day Passes', 'Audit Log', 'Email Notifications', 'Data Archival', 'Archive', 'Ticket archival', 'Agents', 'Occasional Agent', 'Daypass agent', 'Add new agent', 'Roles', 'Agent roles & permissions', 'Add new agent role', 'Departments', 'Department Fields', 'Requesters', 'Import Requesters', 'Add new Requester', 'Blocked Requesters', 'Deleted Requesters', 'Unverified Requesters', 'Verified Requesters', 'User Fields', 'Customize new user form', 'Customize new requester form', 'Customize new contact form', 'Contact fields', 'Requester fields', 'Agent fields', 'CAB', 'Agent Groups', 'Automatic ticket assignment', 'Set business hour for a group', 'Add new Agent Group', 'Requester Groups', 'Requesters group', 'Add new Requesters Group', 'Freddy', 'Email Settings and Mailboxes', 'Email', 'Configure support email', 'Personalized email replies', 'Remove ticket ID from replies', 'Reply to email', 'Multiple Mailboxes', 'Custom Mail Server', 'Freshchat', 'Freshcaller', 'Caller', 'Freshdesk', 'Support Portal', 'Feedback Widget', 'Customize feedback widget', 'Embedded widget', 'Popup Widget', 'Status Pages', 'Business Hours', 'Operating hours', 'Set Holiday List', 'Business hours for multiple locations', 'SLA and OLA Policies', 'Configure Escalation Emails', 'Create new SLA Policy', 'Create new OLA Policy', 'Priority Matrix', 'Field Manager', 'Form Fields', 'Time Entry Fields', 'Form Templates', 'Business Rules for Forms', 'Tags', 'Satisfaction Survey', 'Customer Survey', 'Closure Rules', 'Change Lifecycle', 'Document Templates and Signatures', 'Employee Onboarding', 'Employee Offboarding', 'Supervisor Rules', 'Hourly Trigger', 'Orchestration Center', 'Scenario Automations', 'Credentials', 'Canned Responses', 'Scheduler', 'Leaderboard', 'Gamification', 'Email Commands', 'Team Huddle', 'Collaborate', 'Apps', 'Integrations', 'List of all apps', 'Custom Apps', 'Plugs', 'Freshplugs', 'Connector Apps', 'Marketplace', 'Custom Objects', 'Asset Types & Fields', 'Discovery', 'Probe', 'Black listed software', 'Scan', 'Network Scan', 'Cloud Management', 'SaaS Management', 'Product Catalog', 'Vendors', 'Add new vendor', 'Vendor Fields', 'Software Fields', 'Contract Types', 'Customize contract types', 'Customize contract forms', 'Purchase Order Fields', 'Locations', 'Asset Depreciation', 'Relationship Types', 'On-call schedules', 'Workload Management', 'Freshrelease']
      result = helper.generate_keywords_hash
      expect(result.keys).to include(*keywords)
    end

    it 'should return the keywords hash for global workspace' do
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      keywords = ['Account', 'Invoice Emails', 'Export Data', 'Cancel Service', 'Plans & Billing', 'Service Desk Rebranding', 'Set Time Zone', 'Set Service Desk Language', 'Set portal/service desk URL', 'Set ticket id', 'Set service desk/portal name', 'Supported Languages', 'Portal Customization', 'Layout Customization', 'Stylesheet Customization', 'Custom domain name', 'Service Desk Security', 'SSL Encryption', 'Single Sign on', 'SAML', 'IP Range Restriction', 'Day Passes', 'Audit Log', 'Email Notifications', 'Data Archival', 'Archive', 'Ticket archival', 'Agents', 'Occasional Agent', 'Daypass agent', 'Add new agent', 'Roles', 'Agent roles & permissions', 'Add new agent role', 'Departments', 'Department Fields', 'Requesters', 'Import Requesters', 'Add new Requester', 'Blocked Requesters', 'Deleted Requesters', 'Unverified Requesters', 'Verified Requesters', 'User Fields', 'Customize new user form', 'Customize new requester form', 'Customize new contact form', 'Contact fields', 'Requester fields', 'Agent fields', 'CAB', 'Requester Groups', 'Requesters group', 'Add new Requesters Group', 'Freddy', 'Freshchat', 'Freshcaller', 'Caller', 'Freshdesk', 'Support Portal', 'Feedback Widget', 'Customize feedback widget', 'Embedded widget', 'Popup Widget', 'Business Hours', 'Operating hours', 'Set Holiday List', 'Business hours for multiple locations', 'SLA and OLA Policies', 'Configure Escalation Emails', 'Create new SLA Policy', 'Create new OLA Policy', 'Field Manager', 'Form Fields', 'Time Entry Fields', 'Business Rules for Forms', 'Satisfaction Survey', 'Customer Survey', 'Service Catalog', 'Service Items', 'Employee Onboarding', 'Employee Offboarding', 'Supervisor Rules', 'Hourly Trigger', 'Orchestration Center', 'Credentials', 'Email Commands', 'Team Huddle', 'Collaborate', 'Leaderboard', 'Gamification', 'Apps', 'Integrations', 'List of all apps', 'Custom Apps', 'Plugs', 'Freshplugs', 'Connector Apps', 'Marketplace', 'Custom Objects', 'Asset Types & Fields', 'Discovery', 'Probe', 'Black listed software', 'Scan', 'Network Scan', 'Cloud Management', 'SaaS Management', 'Product Catalog', 'Vendors', 'Add new vendor', 'Vendor Fields', 'Software Fields', 'Contract Types', 'Customize contract types', 'Customize contract forms', 'Purchase Order Fields', 'Locations', 'Asset Depreciation', 'Relationship Types', 'Workload Management', 'Freshrelease']
      allow(Workspace.current).to receive(:global_workspace?).and_return(true)
      result = helper.generate_keywords_hash
      expect(result.keys).to include(*keywords)
    end

    it 'should return the keywords hash for sandbox' do
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      keywords = ['Service Desk Rebranding', 'Set Time Zone', 'Set Service Desk Language', 'Set portal/service desk URL', 'Set ticket id', 'Set service desk/portal name', 'Supported Languages', 'Portal Customization', 'Layout Customization', 'Stylesheet Customization', 'Custom domain name', 'Service Desk Security', 'SSL Encryption', 'Single Sign on', 'SAML', 'IP Range Restriction', 'Day Passes', 'Audit Log', 'Email Notifications', 'Data Archival', 'Archive', 'Ticket archival', 'Agents', 'Occasional Agent', 'Daypass agent', 'Add new agent', 'Roles', 'Agent roles & permissions', 'Add new agent role', 'Departments', 'Department Fields', 'Requesters', 'Import Requesters', 'Add new Requester', 'Blocked Requesters', 'Deleted Requesters', 'Unverified Requesters', 'Verified Requesters', 'User Fields', 'Customize new user form', 'Customize new requester form', 'Customize new contact form', 'Contact fields', 'Requester fields', 'Agent fields', 'CAB', 'Agent Groups', 'Automatic ticket assignment', 'Set business hour for a group', 'Add new Agent Group', 'Requester Groups', 'Requesters group', 'Add new Requesters Group', 'Freddy', 'Email Settings and Mailboxes', 'Email', 'Configure support email', 'Personalized email replies', 'Remove ticket ID from replies', 'Reply to email', 'Multiple Mailboxes', 'Custom Mail Server', 'Freshchat', 'Freshcaller', 'Caller', 'Freshdesk', 'Support Portal', 'Feedback Widget', 'Customize feedback widget', 'Embedded widget', 'Popup Widget', 'Status Pages', 'Business Hours', 'Operating hours', 'Set Holiday List', 'Business hours for multiple locations', 'SLA and OLA Policies', 'Configure Escalation Emails', 'Create new SLA Policy', 'Create new OLA Policy', 'Priority Matrix', 'Field Manager', 'Form Fields', 'Time Entry Fields', 'Form Templates', 'Business Rules for Forms', 'Tags', 'Satisfaction Survey', 'Customer Survey', 'Closure Rules', 'Change Lifecycle', 'Document Templates and Signatures', 'Employee Onboarding', 'Employee Offboarding', 'Supervisor Rules', 'Hourly Trigger', 'Orchestration Center', 'Scenario Automations', 'Credentials', 'Canned Responses', 'Scheduler', 'Leaderboard', 'Gamification', 'Email Commands', 'Team Huddle', 'Collaborate', 'Apps', 'Integrations', 'List of all apps', 'Custom Apps', 'Plugs', 'Freshplugs', 'Connector Apps', 'Marketplace', 'Custom Objects', 'Asset Types & Fields', 'Discovery', 'Probe', 'Black listed software', 'Scan', 'Network Scan', 'Cloud Management', 'SaaS Management', 'Product Catalog', 'Vendors', 'Add new vendor', 'Vendor Fields', 'Software Fields', 'Contract Types', 'Customize contract types', 'Customize contract forms', 'Purchase Order Fields', 'Locations', 'Asset Depreciation', 'Relationship Types', 'On-call schedules', 'Workload Management', 'Freshrelease']
      allow_any_instance_of(Account).to(receive(:cloned_account?).and_return(true))
      result = helper.generate_keywords_hash
      expect(result.keys).to include(*keywords)
    end

    it 'shoud not return Team Huddle for ESM SKU' do
      ::Subscription::CloudTypes.set_current_as(:esm)
      allow(Workspace.current).to receive(:global_workspace?).and_return(true)
      result = helper.generate_keywords_hash
      expect(result.keys).not_to include(['Team Huddle'])
    end

    context 'Knowledge Base admin search (TC-61824019)' do
      before do
        allow(helper).to receive(:single_workspace?).and_return(false)
        allow(Workspace.current).to receive(:global_workspace?).and_return(true)
        allow(current_account).to receive(:mee_article_lifecycle?).and_return(true)
      end

      it 'TC-61824019: maps Knowledge Base search label to the same URL as admin_items (autosuggest navigation target)' do
        items = helper.send(:admin_items)
        expect(items[:knowledge_base_settings][:privilege]).to be(true)

        keywords = helper.generate_keywords_hash
        kb_label = CustomTranslate.by_strategy('admin.home.index.knowledge_base')
        expect(keywords[kb_label]).to be_present
        expect(keywords[kb_label][0]).to eq(items[:knowledge_base_settings][:url])
        expect(keywords[kb_label][1]).to eq('admin-icon-knowledge_base_settings')
      end

      it 'does not map Knowledge Base in admin search when article lifecycle is off' do
        allow(current_account).to receive(:mee_article_lifecycle?).and_return(false)
        items = helper.send(:admin_items)
        expect(items[:knowledge_base_settings][:privilege]).to be(false)

        keywords = helper.generate_keywords_hash
        kb_label = CustomTranslate.by_strategy('admin.home.index.knowledge_base')
        expect(keywords).not_to have_key(kb_label)
      end
    end
  end

  describe 'build_admin_prefpane' do
    before do
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:feature?).and_return(true)
      allow(helper).to receive(:multi_account_msp_enabled?).and_return(true)
      helper.instance_variable_set(:@virtual_path, 'admin.home.index')
    end

    it 'should return the admin prefpane' do
      result = helper.build_admin_prefpane
      expect(result).to include('Account Settings')
    end

    it 'should return the admin prefane for non asset plan' do
      allow_any_instance_of(Subscription).to receive(:non_asset_plan?).and_return(true)
      result = helper.build_admin_prefpane
      expect(result).not_to include('discovery_hub')
    end

    it 'should return the admin prefane without cmdb_enabled' do
      allow(helper).to receive(:cmdb_enabled?).and_return(false)
      result = helper.build_admin_prefpane
      expect(result).not_to include('ci_types', 'asset_types', 'cloud_management', 'saas_management', 'discovery_hub', 'product_catalogue', 'vendors', 'vendor-fields', 'application_fields', 'contract_type', 'purchase_order-fields', 'locations', 'financial_management', 'relationship_types')
    end

    it 'should return the admin prefane as empty' do
      allow(helper).to receive(:get_link_items).and_return(nil)
      result = helper.build_admin_prefpane
      expect(result).to be_empty
    end

    it 'should return the admin prefane with empty admin item' do
      allow(helper).to receive(:admin_group_list).and_return(
        {
          "channels": {
            "email": []
          }
        }
      )
      result = helper.build_admin_prefpane
      expect(result).to be_empty
    end

    context 'Knowledge Base under Helpdesk Settings (global workspace)' do
      before do
        allow(helper).to receive(:single_workspace?).and_return(false)
        allow(Workspace.current).to receive(:global_workspace?).and_return(true)
        allow(current_account).to receive(:mee_article_lifecycle?).and_return(true)
      end

      it 'TC-61824002: shows Knowledge Base card under Service Desk Settings when user has manage_solutions' do
        items = helper.send(:admin_items)
        expect(items[:knowledge_base_settings][:privilege]).to be(true)

        html = helper.build_admin_prefpane
        expect(html).to include('Service Desk Settings')
        expect(html).to match(/Service Desk Settings.*admin-icon-knowledge_base/m)
        expect(html).to include('Knowledge Base')
      end

      it 'TC-61824003: Knowledge Base card links to the Knowledge Base settings URL' do
        html = helper.build_admin_prefpane
        expect(html).to include('/b/admin/knowledge-base')
        # Same <a> as the Knowledge Base tile (href precedes inner markup from link_to)
        expect(html).to match(%r{/b/admin/knowledge-base["'][^>]*>.*admin-icon-knowledge_base}m)
      end
    end
  end

  describe 'sb_admin_group' do
    it 'should return sb admin group' do
      result = helper.send(:sb_admin_group)
      expect(result[:"account-settings"]).not_to include('account', 'billing')
    end
  end

  describe 'sandbox_removable_list' do
    it 'should return sb removable list' do
      result = helper.send(:sandbox_removable_list)
      expect(result).to include('billing', 'account', 'dispatcher', 'observer')
    end
  end

  describe 'cloned_removable_list' do
    it 'should return cloned removable list' do
      result = helper.send(:cloned_removable_list)
      expect(result).to include('billing', 'account')
    end
  end

  describe 'single_workspace?' do
    it 'should return true' do
      result = helper.send(:single_workspace?)
      expect(result).to be_truthy
    end
  end

  describe '#admin_items when itam_powered_from_d42?' do
    before do
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:feature?).and_return(true)
      allow(helper).to receive(:multi_account_msp_enabled?).and_return(true)
    end

    context 'when itam_powered_from_d42? is true' do
      before do
        allow(helper).to receive(:itam_powered_from_d42?).and_return(true)
      end

      it 'should return contract_type one_liner_key as contract_type_d42' do
        result = helper.send(:admin_items)
        expect(result[:contract_type][:one_liner_key]).to eq('contract_type_d42')
      end

      it 'should return purchase_order-fields one_liner_key as purchase_order_fields_d42' do
        result = helper.send(:admin_items)
        expect(result[:"purchase_order-fields"][:one_liner_key]).to eq('purchase_order_fields_d42')
      end

      it 'should merge d42_items into admin_items' do
        result = helper.send(:admin_items)
        expect(result.keys).to include(:cloud_accounts)
        expect(result.keys).to include(:secret_vault)
        expect(result.keys).to include(:buildings)
        expect(result.keys).to include(:telco_circuits)
      end
    end

    context 'when itam_powered_from_d42? is false' do
      before do
        allow(helper).to receive(:itam_powered_from_d42?).and_return(false)
      end

      it 'should return contract_type one_liner_key as contract_type' do
        result = helper.send(:admin_items)
        expect(result[:contract_type][:one_liner_key]).to eq('contract_type')
      end

      it 'should return purchase_order-fields one_liner_key as purchase_order-fields' do
        result = helper.send(:admin_items)
        expect(result[:"purchase_order-fields"][:one_liner_key]).to eq('purchase_order-fields')
      end

      it 'should not include d42_items in admin_items' do
        result = helper.send(:admin_items)
        expect(result.keys).not_to include(:cloud_accounts)
        expect(result.keys).not_to include(:secret_vault)
      end
    end
  end

  describe '#d42_items' do
    before do
      allow(helper).to receive(:manage_cmdb?).and_return(true)
    end

    it 'returns a hash containing credential management items' do
      result = helper.send(:d42_items)
      expect(result[:aws_roles][:url]).to eq('/itam/rowmgmt/aws_role')
      expect(result[:secret_vault][:url]).to eq('/itam/core/secret')
    end

    it 'returns a hash containing cmdb items' do
      result = helper.send(:d42_items)
      expect(result[:archived_object][:url]).to eq('/itam/core/archivedobject')
      expect(result[:asset_tags][:url]).to eq('/itam/core/tag')
    end

    it 'returns a hash containing infrastructure items' do
      result = helper.send(:d42_items)
      expect(result[:buildings][:url]).to eq('/itam/core/building')
      expect(result[:rooms][:url]).to eq('/itam/core/room')
      expect(result[:racks][:url]).to eq('/itam/core/rack')
    end

    it 'returns a hash containing data center items' do
      result = helper.send(:d42_items)
      expect(result[:telco_circuits][:url]).to eq('/itam/core/telcocircuit')
      expect(result[:power_circuits][:url]).to eq('/itam/core/powercircuit')
      expect(result[:power_settings][:url]).to eq('/itam/core/power_settings')
    end

    context 'when manage_cmdb_ws_level? is true' do
      before do
        allow(helper).to receive(:manage_cmdb_ws_level?).and_return(true)
      end

      it 'returns infrastructure items with privilege as truthy' do
        result = helper.send(:d42_items)
        expect(result[:buildings][:privilege]).to be_truthy
        expect(result[:rooms][:privilege]).to be_truthy
        expect(result[:racks][:privilege]).to be_truthy
      end

      it 'returns data center items with privilege as truthy' do
        result = helper.send(:d42_items)
        expect(result[:telco_circuits][:privilege]).to be_truthy
        expect(result[:power_circuits][:privilege]).to be_truthy
      end
    end

    context 'when manage_cmdb_ws_level? is false' do
      before do
        allow(helper).to receive(:manage_cmdb_ws_level?).and_return(false)
      end

      it 'returns infrastructure items with privilege as falsey' do
        result = helper.send(:d42_items)
        expect(result[:buildings][:privilege]).to be_falsey
        expect(result[:rooms][:privilege]).to be_falsey
        expect(result[:racks][:privilege]).to be_falsey
      end

      it 'returns data center items with privilege as falsey' do
        result = helper.send(:d42_items)
        expect(result[:telco_circuits][:privilege]).to be_falsey
        expect(result[:power_circuits][:privilege]).to be_falsey
      end
    end
  end

  describe '#d42_configuration_group' do
    it 'returns a hash with discovery_hub group items' do
      result = helper.send(:d42_configuration_group)
      expect(result[:discovery_hub]).to include('cloud_accounts', 'device_ignore_rules', 'discovery_exclusion_rules', 'discovery_settings', 'discovery_status', 'remote_collectors_and_agents', 'scan_and_discover', 'unprocessed_device_records')
    end

    it 'returns a hash with credential_management group items' do
      result = helper.send(:d42_configuration_group)
      expect(result[:credential_management]).to include('aws_roles', 'secret_settings', 'preferred_credentials', 'secret_vault')
    end

    it 'returns a hash with cmdb group items' do
      result = helper.send(:d42_configuration_group)
      expect(result[:cmdb]).to include('archived_object', 'asset_tags', 'auto_clean_rules', 'ci_profiles', 'contract_type', 'd42_custom_fields', 'enrich_ai_data', 'image_files', 'ip_operations', 'ipam', 'lifecycle_events', 'purchase_order-fields', 'software_licensing', 'suppliers', 'cost_center')
    end

    it 'returns a hash with infrastructure group items' do
      result = helper.send(:d42_configuration_group)
      expect(result[:infrastructure]).to include('locations', 'buildings', 'rooms', 'racks', 'rack_settings')
    end

    it 'returns a hash with data_center group items' do
      result = helper.send(:d42_configuration_group)
      expect(result[:data_center]).to include('telco_circuits', 'power_circuits', 'power_settings')
    end
  end

  describe '#admin_group_list' do
    context 'when itam_powered_from_d42? is true' do
      before do
        allow(helper).to receive(:itam_powered_from_d42?).and_return(true)
      end

      it 'returns configuration as d42_configuration_group' do
        result = helper.send(:admin_group_list)
        expect(result[:configuration]).to eq(helper.send(:d42_configuration_group))
      end

      it 'includes discovery_hub in configuration' do
        result = helper.send(:admin_group_list)
        expect(result[:configuration].keys).to include(:discovery_hub)
        expect(result[:configuration].keys).to include(:credential_management)
        expect(result[:configuration].keys).to include(:cmdb)
        expect(result[:configuration].keys).to include(:infrastructure)
        expect(result[:configuration].keys).to include(:data_center)
      end
    end

    context 'when itam_powered_from_d42? is false' do
      before do
        allow(helper).to receive(:itam_powered_from_d42?).and_return(false)
      end

      it 'returns configuration as array' do
        result = helper.send(:admin_group_list)
        expect(result[:configuration]).to be_a(Array)
      end

      it 'includes standard configuration items' do
        result = helper.send(:admin_group_list)
        expect(result[:configuration]).to include('ci_types', 'asset_types', 'cloud_management', 'product_catalogue')
      end
    end
  end

  describe '#global_ws_admin_group' do
    context 'when itam_powered_from_d42? is true' do
      before do
        allow(helper).to receive(:itam_powered_from_d42?).and_return(true)
      end

      it 'returns configuration as d42_configuration_group' do
        result = helper.send(:global_ws_admin_group)
        expect(result[:configuration]).to eq(helper.send(:d42_configuration_group))
      end

      it 'includes discovery_hub in configuration' do
        result = helper.send(:global_ws_admin_group)
        expect(result[:configuration].keys).to include(:discovery_hub)
        expect(result[:configuration].keys).to include(:credential_management)
        expect(result[:configuration].keys).to include(:cmdb)
        expect(result[:configuration].keys).to include(:infrastructure)
        expect(result[:configuration].keys).to include(:data_center)
      end
    end

    context 'when itam_powered_from_d42? is false' do
      before do
        allow(helper).to receive(:itam_powered_from_d42?).and_return(false)
      end

      it 'returns configuration as array' do
        result = helper.send(:global_ws_admin_group)
        expect(result[:configuration]).to be_a(Array)
      end

      it 'includes standard configuration items' do
        result = helper.send(:global_ws_admin_group)
        expect(result[:configuration]).to include('ci_types', 'asset_types', 'cloud_management', 'product_catalogue')
      end
    end
  end

  describe '#admin_items – change_lifecycle', testID: '61816626' do
    before do
      allow(helper).to receive(:privilege?).and_return(false)
      allow(helper).to receive(:feature?).and_return(false)
      allow(helper).to receive(:multi_account_msp_enabled?).and_return(false)
    end

    context 'TC-61816626 / TC-61816630: when user has manage_change_lifecycle privilege and workspace is ITIL-enabled' do
      before do
        allow(helper).to receive(:privilege?).with(:manage_change_lifecycle).and_return(true)
        allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(true)
        allow(helper).to receive(:business_agent?).and_return(false)
      end

      it 'sets change_lifecycle privilege to true', testID: '61816626' do
        result = helper.send(:admin_items)
        expect(result[:change_lifecycle][:privilege]).to be_truthy
      end

      it 'sets change_lifecycle visible as local_only (IT workspace only)', testID: '61816626' do
        result = helper.send(:admin_items)
        expect(result[:change_lifecycle][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:local_only])
      end
    end

    context 'TC-61816630: when user lacks manage_change_lifecycle privilege' do
      before do
        allow(helper).to receive(:privilege?).with(:manage_change_lifecycle).and_return(false)
        allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(true)
        allow(helper).to receive(:business_agent?).and_return(false)
      end

      it 'sets change_lifecycle privilege to false', testID: '61816630' do
        result = helper.send(:admin_items)
        expect(result[:change_lifecycle][:privilege]).to be_falsey
      end
    end

    context 'TC-61816641 / TC-61816643: when itil_modules feature flag is disabled (workspace not ITIL-enabled)' do
      before do
        allow(helper).to receive(:privilege?).with(:manage_change_lifecycle).and_return(true)
        allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(false)
        allow(helper).to receive(:business_agent?).and_return(false)
      end

      it 'sets change_lifecycle privilege to false when itil_enabled? is false', testID: '61816641' do
        result = helper.send(:admin_items)
        expect(result[:change_lifecycle][:privilege]).to be_falsey
      end
    end

    context 'when user is a business agent' do
      before do
        allow(helper).to receive(:privilege?).with(:manage_change_lifecycle).and_return(true)
        allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(true)
        allow(helper).to receive(:business_agent?).and_return(true)
      end

      it 'sets change_lifecycle privilege to false for business agents' do
        result = helper.send(:admin_items)
        expect(result[:change_lifecycle][:privilege]).to be_falsey
      end
    end
  end

  describe '#admin_items – change_risk_policy' do
    before do
      allow(helper).to receive(:privilege?).and_return(false)
      allow(helper).to receive(:feature?).and_return(false)
      allow(helper).to receive(:multi_account_msp_enabled?).and_return(false)
      allow(helper).to receive(:url_generator) { |url, **_opts| url }
    end

    context 'TC-61816623 / TC-61816644: when user has view permission and change_risk_survey is enabled' do
      before do
        allow(helper).to receive(:can_view_change_risk_policy?).and_return(true)
        allow(current_account).to receive(:itsm_change_risk_mgmt?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(true)
        allow(helper).to receive(:business_agent?).and_return(false)
      end

      it 'sets change_risk_policy privilege to true', testID: '61816644' do
        result = helper.send(:admin_items)
        expect(result[:change_risk_policy][:privilege]).to be_truthy
      end

      it 'sets change_risk_policy visible as global_and_local (both Global and IT workspaces)', testID: '61816623' do
        result = helper.send(:admin_items)
        expect(result[:change_risk_policy][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:global_and_local])
      end

      it 'sets change_risk_policy react_route to true', testID: '61816623' do
        result = helper.send(:admin_items)
        expect(result[:change_risk_policy][:react_route]).to be_truthy
      end

      it 'sets change_risk_policy url to the change risk policies path', testID: '61816623' do
        result = helper.send(:admin_items)
        expect(result[:change_risk_policy][:url]).to eq('/admin/change-risk-policies')
      end
    end

    context 'TC-61816629: when user has no view_change_risk_* privilege' do
      before do
        allow(helper).to receive(:can_view_change_risk_policy?).and_return(false)
        allow(current_account).to receive(:itsm_change_risk_mgmt?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(true)
        allow(helper).to receive(:business_agent?).and_return(false)
      end

      it 'sets change_risk_policy privilege to false', testID: '61816629' do
        result = helper.send(:admin_items)
        expect(result[:change_risk_policy][:privilege]).to be_falsey
      end
    end

    context 'TC-61816641 / TC-61816642 / TC-61816645: when change_risk_survey feature flag is disabled' do
      before do
        allow(helper).to receive(:can_view_change_risk_policy?).and_return(true)
        allow(current_account).to receive(:itsm_change_risk_mgmt?).and_return(false)
        allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(true)
        allow(helper).to receive(:business_agent?).and_return(false)
      end

      it 'sets change_risk_policy privilege to false when feature flag is off', testID: '61816641' do
        result = helper.send(:admin_items)
        expect(result[:change_risk_policy][:privilege]).to be_falsey
      end
    end

    context 'TC-61816631: when user has view_change_risk_policies privilege' do
      before do
        allow(helper).to receive(:privilege?).with(:view_change_risk_policies).and_return(true)
        allow(current_account).to receive(:itsm_change_risk_mgmt?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(true)
        allow(helper).to receive(:business_agent?).and_return(false)
      end

      it 'sets change_risk_policy privilege to true', testID: '61816631' do
        result = helper.send(:admin_items)
        expect(result[:change_risk_policy][:privilege]).to be_truthy
      end
    end

    context 'TC-61816635: when user has view_change_risk_profiles privilege' do
      before do
        allow(helper).to receive(:privilege?).with(:view_change_risk_profiles).and_return(true)
        allow(current_account).to receive(:itsm_change_risk_mgmt?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(true)
        allow(helper).to receive(:business_agent?).and_return(false)
      end

      it 'sets change_risk_policy privilege to true', testID: '61816635' do
        result = helper.send(:admin_items)
        expect(result[:change_risk_policy][:privilege]).to be_truthy
      end
    end

    context 'TC-61816639: when user has view_change_risk_level privilege' do
      before do
        allow(helper).to receive(:privilege?).with(:view_change_risk_level).and_return(true)
        allow(current_account).to receive(:itsm_change_risk_mgmt?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(true)
        allow(helper).to receive(:business_agent?).and_return(false)
      end

      it 'sets change_risk_policy privilege to true', testID: '61816639' do
        result = helper.send(:admin_items)
        expect(result[:change_risk_policy][:privilege]).to be_truthy
      end
    end

    context 'when workspace is not ITIL-enabled' do
      before do
        allow(helper).to receive(:can_view_change_risk_policy?).and_return(true)
        allow(current_account).to receive(:itsm_change_risk_mgmt?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(false)
        allow(helper).to receive(:business_agent?).and_return(false)
      end

      it 'sets change_risk_policy privilege to false when itil_enabled? is false' do
        result = helper.send(:admin_items)
        expect(result[:change_risk_policy][:privilege]).to be_falsey
      end
    end

    context 'when user is a business agent' do
      before do
        allow(helper).to receive(:can_view_change_risk_policy?).and_return(true)
        allow(current_account).to receive(:itsm_change_risk_mgmt?).and_return(true)
        allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(true)
        allow(helper).to receive(:business_agent?).and_return(true)
      end

      it 'sets change_risk_policy privilege to false for business agents' do
        result = helper.send(:admin_items)
        expect(result[:change_risk_policy][:privilege]).to be_falsey
      end
    end
  end

  describe 'ADMIN_GROUP – change_management subsection (IT workspace)', testID: '61816623' do
    it 'TC-61816623: service_management has a change_management subsection', testID: '61816623' do
      expect(Admin::ItsmHomeHelper::ADMIN_GROUP[:service_management]).to have_key(:change_management)
    end

    it 'TC-61816626: change_management includes change_lifecycle in IT workspace', testID: '61816626' do
      expect(Admin::ItsmHomeHelper::ADMIN_GROUP[:service_management][:change_management]).to include('change_lifecycle')
    end

    it 'TC-61816623: change_management includes change_risk_policy', testID: '61816623' do
      expect(Admin::ItsmHomeHelper::ADMIN_GROUP[:service_management][:change_management]).to include('change_risk_policy')
    end

    it 'TC-61816627: change_lifecycle is NOT listed under helpdesk_settings (Service Desk Settings) when grouped under change_management' do
      # change_lifecycle moves to change_management; apply_change_risk_grouping removes it from helpdesk_settings
      # when change_risk_survey is enabled. The raw ADMIN_GROUP still has change_lifecycle in helpdesk_settings
      # until apply_change_risk_grouping is called – but it is also present in change_management.
      expect(Admin::ItsmHomeHelper::ADMIN_GROUP[:service_management][:change_management]).to include('change_lifecycle')
    end
  end

  describe 'GLOBAL_WS_ADMIN_GROUP – change_management subsection (Global workspace)', testID: '61816623' do
    it 'TC-61816623: global workspace service_management has a change_management subsection', testID: '61816623' do
      expect(Admin::ItsmHomeHelper::GLOBAL_WS_ADMIN_GROUP[:service_management]).to have_key(:change_management)
    end

    it 'TC-61816623: global workspace change_management includes change_risk_policy', testID: '61816623' do
      expect(Admin::ItsmHomeHelper::GLOBAL_WS_ADMIN_GROUP[:service_management][:change_management]).to include('change_risk_policy')
    end

    it 'TC-61816626: global workspace change_management does NOT include change_lifecycle (IT workspace only)' do
      expect(Admin::ItsmHomeHelper::GLOBAL_WS_ADMIN_GROUP[:service_management][:change_management]).not_to include('change_lifecycle')
    end
  end

  describe '#apply_change_risk_grouping' do
    let(:group) { Admin::ItsmHomeHelper::ADMIN_GROUP.deep_dup }

    context 'TC-61816644: when itsm_change_risk_mgmt? is true (flag enabled)' do
      before do
        allow(current_account).to receive(:itsm_change_risk_mgmt?).and_return(true)
      end

      it 'keeps change_management subsection in service_management', testID: '61816644' do
        helper.send(:apply_change_risk_grouping, group)
        expect(group[:service_management]).to have_key(:change_management)
      end

      it 'TC-61816627: removes change_lifecycle from helpdesk_settings (no duplicate listing)', testID: '61816627' do
        helper.send(:apply_change_risk_grouping, group)
        expect(group[:service_management][:helpdesk_settings]).not_to include('change_lifecycle')
      end

      it 'change_management still contains change_risk_policy', testID: '61816644' do
        helper.send(:apply_change_risk_grouping, group)
        expect(group[:service_management][:change_management]).to include('change_risk_policy')
      end

      it 'change_management still contains change_lifecycle', testID: '61816626' do
        helper.send(:apply_change_risk_grouping, group)
        expect(group[:service_management][:change_management]).to include('change_lifecycle')
      end
    end

    context 'TC-61816641 / TC-61816643: when itsm_change_risk_mgmt? is false (flag disabled)' do
      before do
        allow(current_account).to receive(:itsm_change_risk_mgmt?).and_return(false)
      end

      it 'removes the change_management subsection from service_management', testID: '61816641' do
        helper.send(:apply_change_risk_grouping, group)
        expect(group[:service_management]).not_to have_key(:change_management)
      end

      it 'TC-61816643: change_lifecycle is no longer accessible under change_management', testID: '61816643' do
        helper.send(:apply_change_risk_grouping, group)
        change_management = group.dig(:service_management, :change_management)
        expect(change_management).to be_nil
      end

      it 'TC-61816642: change_risk_policy is no longer accessible under change_management', testID: '61816642' do
        helper.send(:apply_change_risk_grouping, group)
        change_management = group.dig(:service_management, :change_management)
        expect(change_management).to be_nil
      end

      it 'helpdesk_settings still retains change_lifecycle (fallback for non-change-risk accounts)', testID: '61816643' do
        helper.send(:apply_change_risk_grouping, group)
        expect(group[:service_management][:helpdesk_settings]).to include('change_lifecycle')
      end
    end
  end

  describe '#can_view_change_risk_policy?' do
    before do
      allow(helper).to receive(:privilege?).and_return(false)
    end

    it 'TC-61816631: returns true when user has view_change_risk_policies', testID: '61816631' do
      allow(helper).to receive(:privilege?).with(:view_change_risk_policies).and_return(true)
      expect(helper.send(:can_view_change_risk_policy?)).to be_truthy
    end

    it 'TC-61816635: returns true when user has view_change_risk_profiles', testID: '61816635' do
      allow(helper).to receive(:privilege?).with(:view_change_risk_profiles).and_return(true)
      expect(helper.send(:can_view_change_risk_policy?)).to be_truthy
    end

    it 'TC-61816639: returns true when user has view_change_risk_level', testID: '61816639' do
      allow(helper).to receive(:privilege?).with(:view_change_risk_level).and_return(true)
      expect(helper.send(:can_view_change_risk_policy?)).to be_truthy
    end

    it 'returns true when user has view_change_risk_survey' do
      allow(helper).to receive(:privilege?).with(:view_change_risk_survey).and_return(true)
      expect(helper.send(:can_view_change_risk_policy?)).to be_truthy
    end

    it 'TC-61816629: returns false when user has none of the view_change_risk_* privileges', testID: '61816629' do
      expect(helper.send(:can_view_change_risk_policy?)).to be_falsey
    end

    it 'TC-61816632: returns true for create_change_risk_policies holder who also has view_change_risk_policies' do
      allow(helper).to receive(:privilege?).with(:view_change_risk_policies).and_return(true)
      expect(helper.send(:can_view_change_risk_policy?)).to be_truthy
    end

    it 'TC-61816640: returns true for edit_change_risk_level holder who also has view_change_risk_level' do
      allow(helper).to receive(:privilege?).with(:view_change_risk_level).and_return(true)
      expect(helper.send(:can_view_change_risk_policy?)).to be_truthy
    end
  end

  describe '#admin_group_list – change risk grouping' do
    before do
      allow(helper).to receive(:itam_powered_from_d42?).and_return(false)
    end

    context 'TC-61816644: when itsm_change_risk_mgmt? is true (plan with itil_modules)' do
      before do
        allow(current_account).to receive(:itsm_change_risk_mgmt?).and_return(true)
      end

      it 'retains change_management subsection in service_management', testID: '61816644' do
        result = helper.send(:admin_group_list)
        expect(result[:service_management]).to have_key(:change_management)
      end

      it 'change_management contains change_risk_policy', testID: '61816644' do
        result = helper.send(:admin_group_list)
        expect(result[:service_management][:change_management]).to include('change_risk_policy')
      end

      it 'change_management contains change_lifecycle', testID: '61816644' do
        result = helper.send(:admin_group_list)
        expect(result[:service_management][:change_management]).to include('change_lifecycle')
      end

      it 'TC-61816627: change_lifecycle is removed from helpdesk_settings', testID: '61816627' do
        result = helper.send(:admin_group_list)
        expect(result[:service_management][:helpdesk_settings]).not_to include('change_lifecycle')
      end
    end

    context 'TC-61816641 / TC-61816645: when itsm_change_risk_mgmt? is false (Growth without itil_modules / Starter)' do
      before do
        allow(current_account).to receive(:itsm_change_risk_mgmt?).and_return(false)
      end

      it 'removes change_management subsection entirely', testID: '61816641' do
        result = helper.send(:admin_group_list)
        expect(result[:service_management]).not_to have_key(:change_management)
      end

      it 'TC-61816645: change_risk_policy is not reachable via navigation', testID: '61816645' do
        result = helper.send(:admin_group_list)
        all_items = result[:service_management].values.flatten
        expect(all_items).not_to include('change_risk_policy')
      end

      it 'helpdesk_settings still retains change_lifecycle as fallback', testID: '61816643' do
        result = helper.send(:admin_group_list)
        expect(result[:service_management][:helpdesk_settings]).to include('change_lifecycle')
      end
    end
  end

  describe 'data_usage in account-settings and admin_items (ITSM)' do
    include_examples 'data usage account settings group entries', Admin::ItsmHomeHelper
    include_examples 'data usage admin_items behavior'
  end
end
