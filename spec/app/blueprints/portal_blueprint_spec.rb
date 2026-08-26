# frozen_string_literal: true
require 'spec_helper'

describe PortalBlueprint, type: :blueprint do

  context 'template_preference view' do

    let(:portal) { Portal.new({ name: Faker::Lorem.words(number: 1).join, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" }) }
    let(:portal_template_preferences) { double('AccountTemplatePreference') }
    let(:portal_preferences) { double('PortalPreference') }

    before do
      allow(portal).to receive_message_chain(:template, :preferences).and_return(portal_template_preferences)
      allow(portal).to receive_message_chain(:current_version, :preferences).and_return(portal_preferences)
    end

    it 'should return preference from portal template if no code designer feature is not enabled' do
      allow(portal).to receive_messages(portal_designer?: false, version_id: 1234)
      response = PortalBlueprint.render_as_hash(portal, {view: :template_preference})
      expect(response).to include(:name, :template_preferences)
      expect(response[:template_preferences]).to eql(portal_template_preferences)
    end

    it 'should return preference from portal template if no code designer feature is enabled and version id not populated' do
      allow(portal).to receive_messages(portal_designer?: true, version_id: nil)
      response = PortalBlueprint.render_as_hash(portal, {view: :template_preference})
      expect(response).to include(:name, :template_preferences)
      expect(response[:template_preferences]).to eql(portal_template_preferences)
    end

    it 'should return preference from portal version preference if no code designer feature is enabled' do
      allow(portal).to receive_messages(portal_designer?: true, version_id: 1234)
      response = PortalBlueprint.render_as_hash(portal, {view: :template_preference})
      expect(response).to include(:name, :template_preferences)
      expect(response[:template_preferences]).to eql(portal_preferences)
    end

  end

  context 'private_api_view_itsm view' do
    let(:portal) { Portal.new({ name: Faker::Lorem.word, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" }) }

    before do
      allow(portal).to receive(:full_url).and_return("https://#{portal.portal_url}")
      allow(portal).to receive(:workspaces).and_return(double(pluck: [], limit: double(ids: []), count: 0, exists?: false))
      allow(portal).to receive(:first_mapped_ws).and_return(double('Workspace', display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
      allow(portal).to receive(:logo).and_return(nil)
      allow(portal).to receive(:fav_icon).and_return(nil)
      allow(portal).to receive(:configs).and_return({})
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(WorkspaceBlueprint).to receive(:render_as_json).and_return([])
    end

    it 'includes department when portal has department (private_api_view_msp)' do
      department = double('Department', id: 1, name: 'Dept')
      allow(portal).to receive(:department).and_return(department)
      allow(Itil::DepartmentBlueprint).to receive(:render_as_json).with(department, view: :public_api).and_return({ id: 1, name: 'Dept' })
      response = PortalBlueprint.render_as_hash(portal, view: :private_api_view_msp)
      expect(response[:department]).to eq({ id: 1, name: 'Dept' })
    end

    it 'returns nil for department when portal has no department (private_api_view_msp)' do
      allow(portal).to receive(:department).and_return(nil)
      response = PortalBlueprint.render_as_hash(portal, view: :private_api_view_msp)
      expect(response[:department]).to be_nil
    end

    it 'renders login_config when present' do
      login_config = double('LoginConfig')
      allow(portal).to receive(:login_config).and_return(login_config)
      allow(Portal::LoginConfigBlueprint).to receive(:render_as_json).with(login_config, view: :private_api).and_return({ type: 'all' })
      response = PortalBlueprint.render_as_hash(portal, view: :private_api_view_itsm)
      expect(response[:login_config]).to eq({ type: 'all' })
    end

    it 'returns empty hash for login_config when blank' do
      allow(portal).to receive(:login_config).and_return(nil)
      response = PortalBlueprint.render_as_hash(portal, view: :private_api_view_itsm)
      expect(response[:login_config]).to eq({})
    end

    it 'renders whitelisted_ip when present' do
      wip = double('WhitelistedIp')
      allow(portal).to receive(:whitelisted_ip).and_return(wip)
      allow(WhitelistedIpBlueprint).to receive(:render_as_json).with(wip, view: :private_api).and_return({ enabled: true })
      response = PortalBlueprint.render_as_hash(portal, view: :private_api_view_itsm)
      expect(response[:whitelisted_ip]).to eq({ enabled: true })
    end

    it 'returns empty hash for whitelisted_ip when blank' do
      allow(portal).to receive(:whitelisted_ip).and_return(nil)
      response = PortalBlueprint.render_as_hash(portal, view: :private_api_view_itsm)
      expect(response[:whitelisted_ip]).to eq({})
    end

    it 'returns MAPPED_WORKSPACES_ALL for mapped_workspaces when global_workspace_mapped?' do
      allow(portal).to receive(:global_workspace_mapped?).and_return(true)
      response = PortalBlueprint.render_as_hash(portal, view: :private_api_view_itsm)
      expect(response[:mapped_workspaces]).to eq(Portal::Constants::MAPPED_WORKSPACES_ALL)
    end

    it 'returns MAPPED_WORKSPACES_SPECIFIC for mapped_workspaces when not global_workspace_mapped?' do
      allow(portal).to receive(:global_workspace_mapped?).and_return(false)
      response = PortalBlueprint.render_as_hash(portal, view: :private_api_view_itsm)
      expect(response[:mapped_workspaces]).to eq(Portal::Constants::MAPPED_WORKSPACES_SPECIFIC)
    end

    it 'returns fav_icon URL when portal has fav_icon' do
      fav_icon = double('FavIcon', attachment_url_for_api: 'https://example.com/fav.ico')
      allow(portal).to receive(:fav_icon).and_return(fav_icon)
      response = PortalBlueprint.render_as_hash(portal, view: :private_api_view_itsm)
      expect(response[:fav_icon]).to eq('https://example.com/fav.ico')
    end

    it 'includes sso_redirect inside preferences (same as Portal#default_sso)' do
      sso = { 'id' => '1', 'uri' => 'https://sso.example', 'display_name' => 'SAML' }
      allow(portal).to receive(:preferences).and_return({ 'tab_color' => '#2362D9', 'sso_redirect' => sso })
      response = PortalBlueprint.render_as_hash(portal, view: :private_api_view_itsm)
      expect(response[:preferences]['sso_redirect']).to eq(sso)
    end

    it 'includes auth_configs when FreshID org v2 is enabled' do
      allow(Account).to receive(:current).and_return(@account)
      allow(portal).to receive(:account).and_return(@account)
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
      modules = [
        {
          'id' => 1,
          'enabled' => true,
          'type' => 'SAML',
          'config' => { 'ui_redirect_uri' => 'https://sso.example', 'display_name' => 'SAML' }
        }
      ]
      allow(portal).to receive(:fetch_authconfig_from_org).with(portal).and_return({ auth_details: { 'modules' => modules } })
      response = PortalBlueprint.render_as_hash(portal, view: :private_api_view_itsm)
      expect(response[:auth_configs]).to eq([{ id: 1, uri: 'https://sso.example', display_name: 'SAML' }])
    end

    it 'returns nil auth_configs when FreshID org v2 is disabled' do
      allow(Account).to receive(:current).and_return(@account)
      allow(portal).to receive(:account).and_return(@account)
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
      response = PortalBlueprint.render_as_hash(portal, view: :private_api_view_itsm)
      expect(response[:auth_configs]).to be_nil
    end
  end

  context 'workspace_view' do
    let(:portal) { Portal.new({ name: Faker::Lorem.word, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" }) }

    before do
      allow(portal).to receive(:full_url).and_return("https://#{portal.portal_url}")
      allow(portal).to receive(:logo_url_from_cache).and_return(nil)
      allow(portal).to receive(:ssl_enabled?).and_return(false)
      allow(portal).to receive(:workspaces_count).and_return(0)
    end

    it 'returns true for mapped_only_to_this_workspace when option is true' do
      response = PortalBlueprint.render_as_hash(portal, view: :workspace_view, mapped_only_to_this_workspace: true)
      expect(response[:mapped_only_to_this_workspace]).to be true
    end

    it 'returns false for mapped_only_to_this_workspace when option is not provided' do
      response = PortalBlueprint.render_as_hash(portal, view: :workspace_view)
      expect(response[:mapped_only_to_this_workspace]).to be false
    end

    it 'returns false for mapped_only_to_this_workspace when option is false' do
      response = PortalBlueprint.render_as_hash(portal, view: :workspace_view, mapped_only_to_this_workspace: false)
      expect(response[:mapped_only_to_this_workspace]).to be false
    end

    it 'returns logo URL from attachment_url_for_api when logo is present' do
      logo = double('PortalLogo', attachment_url_for_api: 'https://cdn.example/portal-logo.png')
      allow(portal).to receive(:logo).and_return(logo)
      response = PortalBlueprint.render_as_hash(portal, view: :workspace_view)
      expect(response[:logo]).to eq('https://cdn.example/portal-logo.png')
    end

    it 'returns nil for logo when logo is absent' do
      allow(portal).to receive(:logo).and_return(nil)
      response = PortalBlueprint.render_as_hash(portal, view: :workspace_view)
      expect(response[:logo]).to be_nil
    end
  end
end
