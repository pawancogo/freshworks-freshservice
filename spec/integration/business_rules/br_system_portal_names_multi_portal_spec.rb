# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'Business rules — System portal field (ITSM multi-portal)', type: :request do
  include PortalApiHelpers
  include Integration::WorkspaceApiHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(user)
    }
  end

  def extract_portal_choices(json)
    system_mod = json.find { |m| m['name'].to_s == 'system' }
    expect(system_mod).to be_present, "expected a 'system' module in filter response: #{json.inspect}"
    portal_field = system_mod['choices'].find { |f| f['name'] == 'portal' }
    expect(portal_field).to be_present, "expected portal field under system in: #{system_mod.inspect}"
    portal_field['choices']
  end

  describe 'global workspace business rules', :aggregate_failures do
    before do
      setup_portal_assumptions
      setup_multiple_portals_account
      make_account_current do
        enable_feature(:business_rules)
        s = Account.current.account_additional_settings
        s.update!(flags: s.flags.merge('itsm_problem_business_rule' => true))
      end

      second_name = "BR Global All Portals #{SecureRandom.hex(4)}"
      create_portal_via_api(
        headers: headers,
        payload: portal_payload_for_all_workspaces(
          portal_name: second_name,
          portal_url: "#{SecureRandom.hex(4)}.example.com"
        )
      )
      expect(response).to have_http_status(:created)

      make_account_current do |account|
        @main_portal_name = account.main_portal_from_cache.name
      end
      @second_portal_name = second_name
    end

    it 'lists all account portals in System → portal for ticket BR filter data', testID: 'TC-61822975' do
      get "/api/_/ws/#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}/business_rules/filter_component_source_data",
          params: { modules: ['system'] },
          headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      choices = extract_portal_choices(JSON.parse(response.body))
      expect(choices.values).to include(@main_portal_name, @second_portal_name)
    end

    it 'lists all account portals in System → portal for problem BR filter data', testID: 'TC-61822976' do
      get "/api/_/itil-business-rule/ws/#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}/problem/configs/filter_component_source_data",
          params: { modules: ['system'] },
          headers: headers

      expect(response).to have_http_status(:ok)
      choices = extract_portal_choices(JSON.parse(response.body))
      expect(choices.values).to include(@main_portal_name, @second_portal_name)
    end

    it 'lists all account portals in System → portal for ticket task BR filter data', testID: 'TC-61822977' do
      get "/api/_/itil-business-rule/ws/#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}/ticket_task/configs/filter_component_source_data",
          params: { modules: ['system'] },
          headers: headers

      expect(response).to have_http_status(:ok)
      choices = extract_portal_choices(JSON.parse(response.body))
      expect(choices.values).to include(@main_portal_name, @second_portal_name)
    end

    it 'lists all account portals in System → portal for problem task BR filter data', testID: 'TC-61822978' do
      get "/api/_/itil-business-rule/ws/#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}/problem_task/configs/filter_component_source_data",
          params: { modules: ['system'] },
          headers: headers

      expect(response).to have_http_status(:ok)
      choices = extract_portal_choices(JSON.parse(response.body))
      expect(choices.values).to include(@main_portal_name, @second_portal_name)
    end
  end

  describe 'local (primary) workspace business rules', :aggregate_failures do
    before do
      setup_portal_assumptions
      setup_multiple_portals_account
      make_account_current do
        enable_feature(:business_rules)
        s = Account.current.account_additional_settings
        s.update!(flags: s.flags.merge('itsm_problem_business_rule' => true))
      end

      ws_name = "BR Iso WS #{SecureRandom.hex(4)}"
      create_workspace(headers: headers, name: ws_name, template_type: 'legal', state: 'active', primary: false)
      expect(response).to have_http_status(:created)
      extra_display_id = JSON.parse(response.body)['id']

      isolated_name = "BR Local Only Portal #{SecureRandom.hex(4)}"
      create_portal_via_api(
        headers: headers,
        payload: portal_payload_for_specific_workspaces(
          portal_name: isolated_name,
          workspace_ids: [extra_display_id],
          portal_url: "#{SecureRandom.hex(4)}.example.com"
        )
      )
      expect(response).to have_http_status(:created)

      make_account_current do |account|
        @main_portal_name = account.main_portal_from_cache.name
      end
      @isolated_portal_name = isolated_name
    end

    it 'lists only portals mapped to the workspace in System → portal for ticket BR filter data', testID: 'TC-61822979' do
      get "/api/_/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/business_rules/filter_component_source_data",
          params: { modules: ['system'] },
          headers: headers

      expect(response).to have_http_status(:ok)
      choices = extract_portal_choices(JSON.parse(response.body))
      expect(choices.values).to include(@main_portal_name)
      expect(choices.values).not_to include(@isolated_portal_name)
    end

    it 'lists only portals mapped to the workspace in System → portal for problem BR filter data', testID: 'TC-61822980' do
      get "/api/_/itil-business-rule/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/problem/configs/filter_component_source_data",
          params: { modules: ['system'] },
          headers: headers

      expect(response).to have_http_status(:ok)
      choices = extract_portal_choices(JSON.parse(response.body))
      expect(choices.values).to include(@main_portal_name)
      expect(choices.values).not_to include(@isolated_portal_name)
    end
  end
end
