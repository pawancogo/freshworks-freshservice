# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::HomeHelperNonEsmExisting, type: :helper do
  include Itil::RouteHelper

  describe 'admin links' do
    before do
      allow(helper).to receive(:current_account).and_return(@account)
      helper.instance_variable_set(:@virtual_path, 'admin.home.index')
    end

    it 'using admin items with item sla_ola' do
      items = ['sla_ola']
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:admin_items).and_return(
        {
          sla_ola: {
            url: resource_locator('sla_policies', :index),
            privilege: true,
            new_pill_hide: false
          }
        }
      )
      allow_any_instance_of(I18n).to receive(:t).and_return('Define service agreements with internal and external stakeholders')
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
      allow_any_instance_of(I18n).to receive(:t).and_return('Manage support portal access and restrict users from unauthorized domains')
      result = helper.admin_link(items)
      expect(result).to include('Manage support portal access and restrict users from unauthorized domains')
    end
  end

  describe 'keywords' do
    before do
      allow(helper).to receive(:current_account).and_return(@account)
      helper.instance_variable_set(:@virtual_path, 'admin.home.index')
    end

    it 'using keywords with item sla_ola' do
      items = ['sla_ola']

      allow(User).to receive(:privilege?).and_return(true)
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
      allow_any_instance_of(I18n).to receive(:t).and_return('SLA and OLA Policies')
      result = helper.keywords(items)
      expect(result).to include('SLA and OLA Policies')
    end

    it 'using keywords with item support_portal' do
      items = ['support_portal']

      allow(User).to receive(:privilege?).and_return(true)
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
      allow_any_instance_of(I18n).to receive(:t).and_return('Support Portal')
      result = helper.keywords(items)
      expect(result).to include('Support Portal')
    end
  end

  describe 'build_admin_prefpane' do
    before do
      @agent.make_current
      allow(helper).to receive(:current_account).and_return(@account)
      allow(helper).to receive(:current_user).and_return(@agent)
      allow(User).to receive(:is_account_admin?).and_return(true)
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:feature?).and_return(true)
      helper.instance_variable_set(:@virtual_path, 'admin.home.index')
    end

    it 'should return the admin prefane for non asset plan' do
      allow_any_instance_of(Subscription).to receive(:non_asset_plan?).and_return(true)
      result = helper.build_admin_prefpane
      expect(result).not_to include('discovery_hub')
    end

    it 'should return the admin prefane for asset plan' do
      result = helper.build_admin_prefpane
      expect(result).to include('ci_types', 'asset_types', 'cloud_management', 'saas_management', 'discovery_hub', 'product_catalogue', 'vendors', 'vendor-fields', 'application_fields', 'contract_type', 'purchase_order-fields', 'locations', 'financial_management', 'relationship_types')
    end

    context 'Knowledge Base under Helpdesk Settings (global workspace)' do
      before do
        helper.instance_variable_set(:@admin_items, nil)
        @agent.make_current
        allow(Workspace.current).to receive(:global_workspace?).and_return(true)
        allow(@account).to receive(:mee_article_lifecycle?).and_return(true)
        allow(helper).to receive(:privilege?).with(:manage_solutions).and_return(true)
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

    context 'Knowledge Base tile only in global workspace (non-ESM admin_link)' do
      before do
        helper.instance_variable_set(:@admin_items, nil)
        @agent.make_current
        allow(helper).to receive(:current_account).and_return(@account)
        allow(helper).to receive(:current_user).and_return(@agent)
        allow(helper).to receive(:privilege?).and_return(true)
        allow(helper).to receive(:privilege?).with(:manage_solutions).and_return(true)
        allow(Workspace).to receive(:single_workspace_mode).and_return(false)
        allow(Workspace.current).to receive(:global_workspace?).and_return(false)
        allow(@account).to receive(:mee_article_lifecycle?).and_return(true)
      end

      it 'does not render the Knowledge Base icon in the prefpane when not in global workspace' do
        items = helper.send(:admin_items)
        kb_settings = items[:knowledge_base_settings]

        expect(helper.privilege?(:manage_solutions)).to be(true)
        expect(@account.mee_article_lifecycle?).to be(true)
        # :privilege on the item also requires global workspace in non-ESM admin_items.
        expect(kb_settings[:privilege]).to be(false)

        html = helper.build_admin_prefpane
        expect(html).not_to include('admin-icon-knowledge_base_settings')
      end
    end
  end

  describe 'generate_keywords_hash' do
    before do
      @agent.make_current
      allow(helper).to receive(:current_account).and_return(@account)
      allow(helper).to receive(:current_user).and_return(@agent)
      allow(helper).to receive(:privilege?).and_return(true)
      allow(helper).to receive(:feature?).and_return(true)
      helper.instance_variable_set(:@virtual_path, 'admin.home.index')
    end

    context 'Knowledge Base admin search (TC-61824019)' do
      before do
        helper.instance_variable_set(:@admin_items, nil)
        @agent.make_current
        allow(helper).to receive(:current_account).and_return(@account)
        allow(helper).to receive(:current_user).and_return(@agent)
        allow(Workspace.current).to receive(:global_workspace?).and_return(true)
        allow(@account).to receive(:mee_article_lifecycle?).and_return(true)
        allow(helper).to receive(:privilege?).with(:manage_solutions).and_return(true)
      end

      it 'TC-61824019: maps Knowledge Base label to the same URL as admin_items' do
        items = helper.send(:admin_items)
        expect(items[:knowledge_base_settings][:privilege]).to be(true)

        keywords = helper.generate_keywords_hash
        kb_label = CustomTranslate.by_strategy('admin.home.index.knowledge_base')
        expect(keywords[kb_label]).to be_present
        expect(keywords[kb_label][0]).to eq(items[:knowledge_base_settings][:url])
        expect(keywords[kb_label][1]).to eq('admin-icon-knowledge_base_settings')
      end

      it 'does not map Knowledge Base in admin search when article lifecycle is off' do
        allow(@account).to receive(:mee_article_lifecycle?).and_return(false)
        items = helper.send(:admin_items)
        expect(items[:knowledge_base_settings][:privilege]).to be(false)

        keywords = helper.generate_keywords_hash
        kb_label = CustomTranslate.by_strategy('admin.home.index.knowledge_base')
        expect(keywords).not_to have_key(kb_label)
      end
    end
  end
end
