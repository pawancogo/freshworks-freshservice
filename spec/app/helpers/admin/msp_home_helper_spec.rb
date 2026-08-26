# frozen_string_literal: true
require 'spec_helper'
require_relative 'admin_home_data_usage_helper_spec'

RSpec.describe Admin::MspHomeHelper, type: :helper, account_mode: :msp do
  include Itil::RouteHelper

  setup :activate_authlogic

  let(:current_account) { Account.current }

  before do
    login_admin
    allow(helper).to receive(:current_user).and_return(User.current)
    allow(helper).to receive(:current_account).and_return(current_account)
    allow(helper).to receive(:multi_account_msp_enabled?).and_return(false)
  end

  describe '#admin_items' do
    before do
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:feature?).and_return(true)
    end

    it 'admin items should return a hash' do
      admin_items = helper.send(:admin_items)
      expect(admin_items).to be_a(Hash)
      expect(admin_items.keys).to include(:contacts, :closure_rules, :agent_group)
    end

    it 'should return tags should visibility as global' do
      result = helper.send(:admin_items)
      expect(result[:tags][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:global_only])
    end

    it 'should return closure rules visibility as global' do
      result = helper.send(:admin_items)
      expect(result[:closure_rules][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:global_only])
    end

    it 'should include servicebot for slack' do
      allow(Workspace.current).to receive(:display_id).and_return(Client::MSP_CLIENT_DISPLAY_ID)
      result = helper.send(:admin_items)
      expect(result[:servicebot_slack]).to be_present
    end

    it 'includes servicebot for msteams' do
      result = helper.send(:admin_items)
      expect(result[:servicebot_msteams]).to be_present
    end

    it 'should return agent group visibility as global' do
      result = helper.send(:admin_items)
      expect(result[:agent_group][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:global_only])
    end

    it 'should return email settings and mailboxes visibility as global and local' do
      result = helper.send(:admin_items)
      expect(result[:email_settings_and_mailboxes][:visible]).to be(Admin::CommonHomeHelper::VISIBILITY[:global_and_local])
      expect(result[:email_settings_and_mailboxes][:one_liner_key]).to eql('email_settings_and_mailboxes_v2')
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
      expect(result).to include('Manage and customize support portals, control')
    end

    it 'using admin items with item contact_group as a local module' do
      items = ['contact_group']
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:admin_items).and_return(
        {
          contact_group: {
            url: '/admin/requester_groups',
            privilege: true,
            one_liner_key: 'contact_group',
            local_module: true
          }
        }
      )
      result = helper.admin_link(items)
      expect(result).to be_empty
    end

    it 'using admin items with item contact_group without privilege' do
      items = ['contact_group']
      allow(helper).to receive(:admin_items).and_return(
        {
          contact_group: {
            url: '/admin/requester_groups',
            privilege: false,
            one_liner_key: 'contact_group',
            local_module: true
          }
        }
      )
      result = helper.admin_link(items)
      expect(result).to be_empty
    end

    it 'using admin items with item contact_group with new pill hide' do
      items = ['contact_group']
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:admin_items).and_return(
        {
          contact_group: {
            url: '/admin/requester_groups',
            privilege: true,
            one_liner_key: 'contact_group',
            new_pill_hide: true
          }
        }
      )
      result = helper.admin_link(items)
      expect(result).to include('new-pill-hide')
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

    it 'using keywords with item companies' do
      items = ['companies']
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      allow(Workspace.current).to receive(:global_workspace?).and_return(true)
      allow(helper).to receive(:admin_items).and_return(
        {
          companies: {
            url: '/admin/department_fields',
            privilege: true,
            name_key: 'companies',
            one_liner_key: 'companies',
            local_module: true,
            visible: Admin::CommonHomeHelper::VISIBILITY[:local_only]
          }
        }
      )
      result = helper.keywords(items)
      expect(result).to be_empty
    end

    it 'using keywords with item contact_group should return value' do
      items = ['contact_group']
      allow(helper).to receive(:admin_items).and_return(
        {
          contact_group: {
            url: '/admin/requester_groups',
            privilege: true,
            local_module: true
          },
          add_contact_group: {
            url: '/admin/requester_groups/new',
            privilege: true,
            visible: 1
          }
        }
      )
      result = helper.keywords(items)
      expect(result.values.flatten).to include('/admin/requester_groups')
      expect(result.values.flatten).to include('/admin/requester_groups/new')
    end

    it 'using keywords with item contact_group should return value based on privilege' do
      items = ['contact_group']
      allow(helper).to receive(:admin_items).and_return(
        {
          contact_group: {
            url: '/admin/requester_groups',
            privilege: true,
            local_module: true
          },
          add_contact_group: {
            url: '/admin/requester_groups/new',
            privilege: false,
            visible: 1
          }
        }
      )
      result = helper.keywords(items)
      expect(result.values.flatten).to include('/admin/requester_groups')
      expect(result.values.flatten).not_to include('/admin/requester_groups/new')
    end
  end

  describe 'generate_keywords_hash' do
    before do
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:feature?).and_return(true)
      helper.instance_variable_set(:@virtual_path, 'admin.home.index')
    end

    it 'should return the keywords hash for local workspace' do
      keywords = ['Email Notifications', 'Email Settings and Mailboxes', 'Email', 'Configure support email', 'Personalized email replies', 'Remove ticket ID from replies', 'Reply to email', 'Multiple Mailboxes', 'Custom Mail Server', 'Business Hours', 'Operating hours', 'Set Holiday List', 'Business hours for multiple locations', 'SLA and OLA Policies', 'Configure Escalation Emails', 'Create new SLA Policy', 'Create new OLA Policy', 'Field Manager', 'Form Fields', 'Time Entry Fields', 'Satisfaction Survey', 'Customer Survey', 'Supervisor Rules', 'Hourly Trigger', 'Credentials']
      result = helper.generate_keywords_hash
      expect(result.keys).to include(*keywords)
    end

    it 'should return the keywords hash for global workspace' do
      keywords = ['Account', 'Agent Groups', 'Automatic ticket assignment', 'Set business hour for a group', 'Add new Agent Group', 'Invoice Emails', 'Export Data', 'Cancel Service', 'Plans & Billing', 'Day Passes', 'Email Notifications', 'Agents', 'Occasional Agent', 'Daypass agent', 'Add new agent', 'Roles', 'Agent roles & permissions', 'Add new agent role', 'User Fields', 'Customize new user form', 'Customize new requester form', 'Customize new contact form', 'Contact fields', 'Requester fields', 'Agent fields', 'Contact Groups', 'Contacts group', 'Add new Contacts Group', 'Business Hours', 'Operating hours', 'Set Holiday List', 'Business hours for multiple locations', 'SLA and OLA Policies', 'Configure Escalation Emails', 'Create new SLA Policy', 'Create new OLA Policy', 'Field Manager', 'Form Fields', 'Time Entry Fields', 'Tags', 'Satisfaction Survey', 'Customer Survey', 'Closure Rules', 'Supervisor Rules', 'Hourly Trigger', 'Credentials', 'Email Settings and Mailboxes', 'Email', 'Configure support email', 'Personalized email replies', 'Remove ticket ID from replies', 'Reply to email', 'Multiple Mailboxes', 'Custom Mail Server']
      allow(Workspace.current).to receive(:global_workspace?).and_return(true)
      result = helper.generate_keywords_hash
      expect(result.keys).to include(*keywords)
    end

    context 'Knowledge Base admin search (TC-61824019)' do
      before do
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
      helper.instance_variable_set(:@virtual_path, 'admin.home.index')
    end

    it 'should return the admin prefpane' do
      result = helper.build_admin_prefpane
      expect(result).to include('Client Settings')
    end

    it 'should return the admin prefane for non asset plan' do
      allow_any_instance_of(Subscription).to receive(:non_asset_plan?).and_return(true)
      result = helper.build_admin_prefpane
      expect(result).not_to include('discovery_hub')
    end

    context 'Knowledge Base under Helpdesk Settings (global workspace)' do
      before do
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
        expect(html).to match(%r{/b/admin/knowledge-base["'][^>]*>.*admin-icon-knowledge_base}m)
      end
    end
  end

  describe 'sb_admin_group' do
    it 'should return empty hash' do
      result = helper.send(:sb_admin_group)
      expect(result).to be_empty
    end
  end

  describe 'single_workspace?' do
    it 'should return false' do
      result = helper.send(:single_workspace?)
      expect(result).to be_falsey
    end
  end

  describe 'sandbox_removable_list' do
    it 'should return empty list' do
      result = helper.send(:sandbox_removable_list)
      expect(result).to be_empty
    end
  end

  describe 'cloned_removable_list' do
    it 'should return empty list' do
      result = helper.send(:cloned_removable_list)
      expect(result).to be_empty
    end
  end

  describe 'data_usage in account-settings and admin_items (MSP)' do
    include_examples 'data usage account settings group entries', Admin::MspHomeHelper
    include_examples 'data usage admin_items behavior'
  end
end
