# frozen_string_literal: true
require_relative '../../integration_spec_helper'

# Comprehensive integration tests for Portals API endpoints
# This test suite validates the behavior of portal-related API endpoints,
# focusing on CRUD operations (Create, Read, Update, Clone, Delete).

RSpec.describe 'API Portals Integration', type: :request do
  include ContactFieldsHelper
  include Itil::ItilModuleHelper

  let(:user) do
    User.find_by(email: 'sample@freshservice.com')
  end

  let(:headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json'
    }
  end

  let(:account) { Account.current }

  before_all do
    make_account_current do
      setup_multiple_portals_account
    end
  end

  before do
    setup_portal_assumptions
  end

  # Test Case: TC-61801284 - Verify that in V1/v2 w/o no code portal accounts, portal is created for All workspaces and published
  describe 'Verify that in V1/v2 w/o no code portal accounts, portal is created for All workspaces and published' do
    before do
      setup_v1_v2_without_no_code_account
    end

    it 'creates portal for all workspaces and lands in Portal settings page', testID: 'TC-61801284' do
      account = Account.current
      expect(account_has_no_code_portal?(account)).to be false

      portal_name = "Test Portal #{SecureRandom.hex(4)}"
      portal_url = "#{SecureRandom.hex(4)}.example.com"

      payload = portal_payload_for_all_workspaces(
        portal_name: portal_name,
        portal_url: portal_url
      )

      create_portal_via_api(headers: headers, payload: payload)

      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      json = JSON.parse(response.body)
      portal_data = verify_portal_response(json, expected_name: portal_name, expected_url: "#{portal_url}")
      portal_id = portal_data['id']

      get_portal_via_api(portal_id: portal_id, headers: headers)

      expect(response).to have_http_status(:ok)
      verify_json = JSON.parse(response.body)
      expect(verify_json['portal']['name']).to eq(portal_name)
      # Remove "http://" or "https://" prefix from portal_url for comparison
      portal_url_from_response = verify_json['portal']['portal_url'].to_s.gsub(%r{^https?://}, '')
      expect(portal_url_from_response).to eq(portal_url)

      verify_portal_for_all_workspaces(portal_id, headers: headers)
      expect(account_has_no_code_portal?(account)).to be false
    end

    it 'creates portal with auto-generated URL when portal_url is blank', testID: 'TC-61801284' do
      portal_name = "Auto URL Portal #{SecureRandom.hex(4)}"
      payload = portal_payload_for_all_workspaces(portal_name: portal_name)

      create_portal_via_api(headers: headers, payload: payload)

      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      portal_data = verify_portal_response(json, expected_name: portal_name)
      expect(portal_data['portal_url']).to be_present
    end

    it 'returns error when portal limit is reached during create', testID: 'TC-61801268' do
      with_subscription_active_for_portal_limits do
        # Get current portal count
        current_portal_count = account.portals.count
        portal_limit = current_portal_count

        # Set portal limit to current count (so we're at the limit)
        make_account_current do |current_account|
          current_account.account_additional_settings.additional_settings[:max_workspaces_limit] = portal_limit
          current_account.account_additional_settings.save
        end

        # Verify we're at the limit
        expect(account.portals.count).to eq(portal_limit)

        # Try to create a new portal when limit is reached
        portal_name = "Limit Test Portal #{SecureRandom.hex(4)}"
        portal_url = "#{SecureRandom.hex(4)}.example.com"

        payload = portal_payload_for_all_workspaces(
          portal_name: portal_name,
          portal_url: portal_url
        )

        create_portal_via_api(headers: headers, payload: payload)

        expect(response).to have_http_status(:bad_request)

        json = JSON.parse(response.body)
        expect(json).to have_key('errors')
        expect(json['errors']).to be_an(Array)
        expect(json['errors'].first).to have_key('code')
        expect(json['errors'].first['code']).to eq('invalid_value')
        expect(json['errors'].first['message']).to include("You've reached the maximum limit of #{portal_limit} portals")
      end
    end
  end

  # Test Case: TC-61801285 - Verify that in V2 no-code portal accounts portal is created for All workspaces and published
  describe 'Verify that in V2 no-code portal accounts portal is created for All workspaces and published' do
    before do
      setup_v2_with_no_code_account
    end

    it 'creates portal for all workspaces and published', testID: 'TC-61801285' do
      portal_name = "V2 Portal #{SecureRandom.hex(4)}"
      portal_url = "#{SecureRandom.hex(4)}.example.com"

      payload = portal_payload_for_all_workspaces(
        portal_name: portal_name,
        portal_url: portal_url
      )

      create_portal_via_api(headers: headers, payload: payload)

      expect(response).to have_http_status(:created)

      json = JSON.parse(response.body)
      portal_data = verify_portal_response(json, expected_name: portal_name)
      portal_id = portal_data['id']

      get_portal_via_api(portal_id: portal_id, headers: headers)
      expect(response).to have_http_status(:ok)
      verify_json = JSON.parse(response.body)
      expect(verify_json['portal']).to be_present

      verify_portal_for_all_workspaces(portal_id, headers: headers)

      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      list_json = JSON.parse(response.body)
      portal_ids = list_json['portals'].map { |p| p['id'] }
      expect(portal_ids).to include(portal_id)

    end
  end

  # Test Case: TC-61801287 - Verify that the admin can delete a non-default portal
  describe 'Verify that the admin can delete a non-default portal' do
    it 'deletes non-default portal successfully', testID: 'TC-61801287' do
      portal_payload = portal_payload_for_all_workspaces(
        portal_name: 'Non-Default Portal'
      )
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      portal_id = JSON.parse(response.body)['portal']['id']

      delete_portal_via_api(portal_id: portal_id, headers: headers)

      expect(response).to have_http_status(:no_content)

      get_portal_via_api(portal_id: portal_id, headers: headers)
      expect(response).to have_http_status(:not_found)
    end

    it 'Return error when trying to delete main portal', testID: 'TC-61801287' do
      list_portals_via_api(headers: headers)
      portals_json = JSON.parse(response.body)
      main_portal = portals_json['portals'].find { |p| p['main_portal'] == true }
      skip 'No main portal exists' unless main_portal

      delete_portal_via_api(portal_id: main_portal['id'], headers: headers)

      expect(response).to have_http_status(:bad_request)

      json = JSON.parse(response.body)
      expect(json).to have_key('errors')
      expect(json['errors']).to be_an(Array)
      expect(json['errors'].first).to have_key('code')
      expect(json['errors'].first['code']).to eq('invalid_value')
      expect(json['errors'].first['message']).to eq('Default portal cannot be deleted')
    end

    it 'Return error when portal has workspace that would become portal-less', testID: 'TC-61801331' do
      workspace = account.workspaces.create(
        name: "Test Workspace #{SecureRandom.hex(4)}",
        account_id: account.id,
        state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:legal]
      )

      portal_payload = portal_payload_for_specific_workspaces(
        portal_name: 'Third Portal',
        workspace_ids: [2],
        portal_url: 'Third.example.com'
      )
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)

      portal_payload = portal_payload_for_specific_workspaces(
        portal_name: 'Single Portal',
        workspace_ids: [workspace.display_id],
        portal_url: 'single.example.com'
      )
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      portal_id = JSON.parse(response.body)['portal']['id']

      list_portals_via_api(headers: headers)
      all_portals = JSON.parse(response.body)['portals']

      main_portal = all_portals.find { |p| p['main_portal'] == true }
      expect(main_portal).to be_present

      # update main portal to Specific Case
      main_portal_update_payload = {
        portal: {
          name: 'main_portal_update_payload',
          workspace_display_ids: [2],
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC
        }
      }
      update_portal_via_api(portal_id: main_portal['id'], headers: headers, payload: main_portal_update_payload)

      expect(response).to have_http_status(:ok)

      delete_portal_via_api(portal_id: portal_id, headers: headers)

      expect(response).to have_http_status(:bad_request)

      json = JSON.parse(response.body)

      expect(json).to have_key('errors')
      expect(json['errors']).to be_an(Array)
      expect(json['errors'].first).to have_key('code')
      expect(json['errors'].first['code']).to eq('invalid_value')
      expect(json['errors'].first['message']).to include('will be left without a portal. Map them to ')
    end

    it 'verify error when main portal is not mapped to all workspaces before secondary portal deletion', testID: 'TC-61801331' do
      workspace = account.workspaces.create(
        name: "Test Workspace #{SecureRandom.hex(4)}",
        account_id: account.id,
        state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:legal]
      )

      portal_payload = portal_payload_for_all_workspaces(
        portal_name: 'Secondary Portal To Delete',
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      secondary_portal_id = JSON.parse(response.body)['portal']['id']

      list_portals_via_api(headers: headers)
      main_portal = JSON.parse(response.body)['portals'].find { |p| p['main_portal'] == true }
      skip 'No main portal exists' unless main_portal

      update_portal_via_api(
        portal_id: main_portal['id'],
        headers: headers,
        payload: {
          portal: {
            name: main_portal['name'],
            workspace_display_ids: [workspace.display_id],
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC
          }
        }
      )
      expect(response).to have_http_status(:ok)

      delete_portal_via_api(portal_id: secondary_portal_id, headers: headers)

      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors'].first['message']).to eq(I18n.t('flash.portal.destroy.main_portal_all_workspaces_required'))
    end

    it 'verify error when main portal login config is not set to all before secondary portal deletion', testID: 'TC-61801331' do
      list_portals_via_api(headers: headers)
      main_portal = JSON.parse(response.body)['portals'].find { |p| p['main_portal'] == true }
      skip 'No main portal exists' unless main_portal

      update_portal_via_api(
        portal_id: main_portal['id'],
        headers: headers,
        payload: {
          portal: {
            name: main_portal['name'],
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
            login_config: { type: 'specific', configs: {} }
          }
        }
      )
      expect(response).to have_http_status(:ok)

      portal_payload = portal_payload_for_all_workspaces(
        portal_name: 'Secondary Portal To Delete',
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      secondary_portal_id = JSON.parse(response.body)['portal']['id']

      delete_portal_via_api(portal_id: secondary_portal_id, headers: headers)

      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors'].first['message']).to eq(I18n.t('flash.portal.destroy.main_portal_login_config_all_required'))
    end
  end

  # Default portal → workspace A, second portal → workspace B, third portal → all workspaces;
  # deleting the third must succeed when A and B remain mapped to the other two portals.
  describe 'Delete tertiary portal mapped to all workspaces (split default / second by workspace)' do
    before do
      headers['HTTP_COOKIE'] = generate_cookie(user)
    end

    it 'deletes the all-workspaces portal when each workspace stays mapped to default or second portal', testID: 'TC-61801331' do
      it_workspace = account.workspaces.create(
        name: "IT #{SecureRandom.hex(4)}",
        account_id: account.id,
        state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:legal]
      )
      hr_workspace = account.workspaces.create(
        name: "HR #{SecureRandom.hex(4)}",
        account_id: account.id,
        state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:legal]
      )
      it_workspace_id = it_workspace.display_id
      hr_workspace_id = hr_workspace.display_id

      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      main_portal = JSON.parse(response.body)['portals'].find { |p| p['main_portal'] == true }
      skip 'No main portal exists' unless main_portal

      hr_portal_payload = portal_payload_for_specific_workspaces(
        portal_name: "P2 HR #{SecureRandom.hex(4)}",
        workspace_ids: [hr_workspace_id],
        portal_url: "#{SecureRandom.hex(4)}-hr.example.com"
      )
      create_portal_via_api(headers: headers, payload: hr_portal_payload)
      expect(response).to have_http_status(:created)
      hr_portal_id = JSON.parse(response.body)['portal']['id']

      all_workspaces_portal_payload = portal_payload_for_all_workspaces(
        portal_name: "P3 All #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}-all.example.com"
      )
      create_portal_via_api(headers: headers, payload: all_workspaces_portal_payload)
      expect(response).to have_http_status(:created)
      all_workspaces_portal_id = JSON.parse(response.body)['portal']['id']

      update_portal_via_api(
        portal_id: main_portal['id'],
        headers: headers,
        payload: {
          portal: {
            name: main_portal['name'],
            workspace_display_ids: [it_workspace_id, 2],
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC
          }
        }
      )
      expect(response).to have_http_status(:ok)

      delete_portal_via_api(portal_id: all_workspaces_portal_id, headers: headers)
      expect(response).to have_http_status(:no_content)

      get_portal_via_api(portal_id: all_workspaces_portal_id, headers: headers)
      expect(response).to have_http_status(:not_found)

      get_portal_via_api(portal_id: main_portal['id'], headers: headers)
      expect(response).to have_http_status(:ok)
      main_mapping = JSON.parse(response.body)['portal']['workspace_display_ids'].map(&:to_i)
      expected_main_workspaces = [it_workspace_id.to_i, 2]
      expect(main_mapping.sort).to eq(expected_main_workspaces.sort)

      get_portal_via_api(portal_id: hr_portal_id, headers: headers)
      expect(response).to have_http_status(:ok)
      hr_mapping = JSON.parse(response.body)['portal']['workspace_display_ids'].map(&:to_i)
      expect(hr_mapping).to eq([hr_workspace_id.to_i])
    end
  end

  # Test Case: Verify portal update validation for workspace portal-less scenario
  describe 'Verify portal update validation' do
    it 'returns error when updating portal to remove workspace that would become portal-less', testID: 'TC-61801331' do
      workspace = account.workspaces.create(
        name: "Test Workspace #{SecureRandom.hex(4)}",
        account_id: account.id,
        state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:legal]
      )

      # Create a new portal with specific workspace new workspace
      portal_payload = portal_payload_for_specific_workspaces(
        portal_name: 'Update Test Portal',
        workspace_ids: [workspace.display_id],
        portal_url: 'updatetest.example.com'
      )
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      portal_id = JSON.parse(response.body)['portal']['id']

      # Get list of portals
      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      portals_json = JSON.parse(response.body)
      portals = portals_json['portals']

      # Find main portal and verify it has specific workspace mapping (not global workspace)
      main_portal = portals.find { |p| p['main_portal'] == true }
      expect(main_portal).to be_present

      main_portal_update_payload = {
        portal: {
          name: 'main_portal_update_payload',
          workspace_display_ids: [2],
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC
        }
      }
      update_portal_via_api(portal_id: main_portal['id'], headers: headers, payload: main_portal_update_payload)

      expect(response).to have_http_status(:ok)

      update_payload = {
        portal: {
          name: 'Update Test Portal',
          workspace_display_ids: [2],
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC
        }
      }
      update_portal_via_api(portal_id: portal_id, headers: headers, payload: update_payload)

      expect(response).to have_http_status(:bad_request)

      json = JSON.parse(response.body)

      expect(json).to have_key('errors')
      expect(json['errors']).to be_an(Array)

      expect(json['errors']).to satisfy do |errors|
        errors.any? do |error|
          error['code'] == 'invalid_value' &&
            error['message'].include?('ill be left without a portal. Map them to a portal first')
          error['message'].include?(workspace.name)
        end
      end

    end

    it 'returns sucess when updating portal to remove workspace that would work if any other portal has global mapped', testID: 'TC-61801331' do
      workspace = account.workspaces.create(
        name: "Test Workspace #{SecureRandom.hex(4)}",
        account_id: account.id,
        state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:legal]
      )

      # Get list of portals
      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      portals_json = JSON.parse(response.body)
      portals = portals_json['portals']

      # Find main portal and verify it has specific workspace mapping (not global workspace)
      main_portal = portals.find { |p| p['main_portal'] == true }
      expect(main_portal).to be_present

      # Get main portal details to check workspace mappings
      get_portal_via_api(portal_id: main_portal['id'], headers: headers)

      main_portal_update_payload = {
        portal: {
          name: 'main_portal_update_payload',
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL
        }
      }
      update_portal_via_api(portal_id: main_portal['id'], headers: headers, payload: main_portal_update_payload)

      expect(response).to have_http_status(:ok)

      # Create a new portal with specific workspace
      portal_payload = portal_payload_for_specific_workspaces(
        portal_name: 'Update Test Portal',
        workspace_ids: [workspace.display_id],
        portal_url: 'updatetest.example.com'
      )
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      portal_id = JSON.parse(response.body)['portal']['id']

      update_payload = {
        portal: {
          name: 'Update Test Portal',
          workspace_display_ids: [2],
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC
        }
      }
      update_portal_via_api(portal_id: portal_id, headers: headers, payload: update_payload)

      expect(response).to have_http_status(:ok)
    end
  end

  # Test Case: TC-61801305 - Verify that the admin can delete a newly added portal
  describe 'Verify that the admin can delete a newly added portal' do
    it 'deletes newly added portal successfully', testID: 'TC-61801305' do
      portal_name = "New Portal #{SecureRandom.hex(4)}"
      portal_url = "#{SecureRandom.hex(4)}.example.com"

      payload = portal_payload_for_all_workspaces(
        portal_name: portal_name,
        portal_url: portal_url
      )

      create_portal_via_api(headers: headers, payload: payload)
      expect(response).to have_http_status(:created)

      json = JSON.parse(response.body)
      portal_id = json['portal']['id']

      list_portals_via_api(headers: headers)
      list_json = JSON.parse(response.body)
      portal_ids = list_json['portals'].map { |p| p['id'] }
      expect(portal_ids).to include(portal_id)

      delete_portal_via_api(portal_id: portal_id, headers: headers)

      expect(response).to have_http_status(:no_content)

      list_portals_via_api(headers: headers)
      list_json = JSON.parse(response.body)
      portal_ids = list_json['portals'].map { |p| p['id'] }
      expect(portal_ids).not_to include(portal_id)
    end
  end

  # Test Case: TC-61801321 - Verify that only admins with 'play god' permission can access 'Support Portal' settings
  describe 'Verify that only admins with \'play god\' permission can access \'Support Portal\' settings' do
    it 'allows access to portal settings with play god permission', testID: 'TC-61801321' do
      admin_with_permission = setup_admin_with_play_god
      headers['HTTP_COOKIE'] = generate_cookie(admin_with_permission)

      existing_portal = account.main_portal || account.portals.first
      skip 'No portal exists' unless existing_portal

      get_portal_via_api(portal_id: existing_portal.id, headers: headers)

      expect(response).to have_http_status(:ok)
    end

    it 'denies access to portal settings without play god permission', testID: 'TC-61801321' do
      admin_without_permission = setup_admin_without_play_god
      headers['HTTP_COOKIE'] = generate_cookie(admin_without_permission)
      existing_portal = account.main_portal || account.portals.first
      skip 'No portal exists' unless existing_portal

      get_portal_via_api(portal_id: existing_portal.id, headers: headers)

      expect(response).to have_http_status(:forbidden)
    end

    it 'denies portal creation without play god permission', testID: 'TC-61801321' do
      admin_without_permission = setup_admin_without_play_god
      headers['HTTP_COOKIE'] = generate_cookie(admin_without_permission)

      portal_name = "Unauthorized Portal #{SecureRandom.hex(4)}"
      payload = portal_payload_for_all_workspaces(portal_name: portal_name)

      create_portal_via_api(headers: headers, payload: payload)

      expect(response).to have_http_status(:forbidden)
    end
  end

  # Test Case: TC-61801354 - Verify portal URL field accepts valid URL and custom SSL is set
  describe 'Verify portal URL field accepts valid URL and custom SSL is set' do
    it 'accepts valid portal URL and sets custom SSL', testID: 'TC-61801354' do
      portal_payload = portal_payload_for_all_workspaces(
        portal_name: 'URL Test Portal',
        portal_url: 'original.example.com',
      )
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      portal_id = JSON.parse(response.body)['portal']['id']

      new_url = "#{SecureRandom.hex(4)}.servicedeskURLprefix.freshservice.com"
      payload = {
        version: 'private',
        format: 'json',
        portal: {
          name: 'URL Test Portal',
          portal_url: new_url,
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
          workspace_display_ids: [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID],
          configs: {}
        }
      }

      update_portal_via_api(portal_id: portal_id, headers: headers, payload: payload)

      expect(response).to have_http_status(:ok)

      # Portal URL is lowercased by format_portal_url callback
      expected_url = new_url.downcase

      json = JSON.parse(response.body)
      portal_data = verify_portal_response(json)
      # Remove "http://" or "https://" prefix from portal_url for comparison
      portal_url_from_response = portal_data['portal_url'].to_s.gsub(%r{^https?://}, '')
      expect(portal_url_from_response).to eq(expected_url)

      get_portal_via_api(portal_id: portal_id, headers: headers)
      verify_json = JSON.parse(response.body)
      # Remove "http://" or "https://" prefix from portal_url for comparison
      portal_url_from_get = verify_json['portal']['portal_url'].to_s.gsub(%r{^https?://}, '')
      expect(portal_url_from_get).to eq(expected_url)
    end
  end

  # Test Case: TC-61801410 - Verify that logged-out users cannot see 'Report an Issue' card when 'logged-in users' is selected for ticket submission
  describe 'Verify that logged-out users cannot see \'Report an Issue\' card when \'logged-in users\' is selected for ticket submission' do
    it 'updates portal config for logged-in users only (anonymous_tickets: false)', testID: 'TC-61801410' do
      portal_payload = portal_payload_for_all_workspaces(
        portal_name: 'Ticket Config Portal',
        portal_url: 'ticketconfig.example.com'
      )
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      portal_id = JSON.parse(response.body)['portal']['id']

      payload = {
        portal: {
          name: 'Ticket Config Portal',
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
          configs: {
            anonymous_tickets: false
          }
        }
      }

      update_portal_via_api(portal_id: portal_id, headers: headers, payload: payload)

      expect(response).to have_http_status(:ok)

      get_portal_via_api(portal_id: portal_id, headers: headers)
      json = JSON.parse(response.body)
      expect(json['portal']['configs']['anonymous_tickets']).to be false
    end
  end

  # Test Case: TC-61801411 - Verify that both logged-in and logged-out users can submit tickets when 'Anyone' is selected for ticket submission
  describe 'Verify that both logged-in and logged-out users can submit tickets when \'Anyone\' is selected for ticket submission' do
    it 'updates portal config for anyone to submit tickets (anonymous_tickets: true)', testID: 'TC-61801411' do
      portal_payload = portal_payload_for_all_workspaces(
        portal_name: 'Anyone Portal',
        portal_url: 'anyone.example.com'
      )
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      portal_id = JSON.parse(response.body)['portal']['id']

      payload = {
        portal: {
          name: 'Anyone Portal',
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
          configs: {
            anonymous_tickets: true
          }
        }
      }

      update_portal_via_api(portal_id: portal_id, headers: headers, payload: payload)

      expect(response).to have_http_status(:ok)

      get_portal_via_api(portal_id: portal_id, headers: headers)
      json = JSON.parse(response.body)
      expect(json['portal']['configs']['anonymous_tickets']).to be true
    end
  end

  # Test Case: Verify portal clone functionality
  describe 'Verify that the admin can CLONE an existing portal' do
    it 'successfully clones a portal with all attributes', testID: 'TC-61801268' do
      portal_name = "Original Portal #{SecureRandom.hex(4)}"
      portal_url = "#{SecureRandom.hex(4)}.example.com"

      # Create original portal
      original_payload = portal_payload_for_all_workspaces(
        portal_name: portal_name,
        portal_url: portal_url
      )
      create_portal_via_api(headers: headers, payload: original_payload)
      expect(response).to have_http_status(:created)
      original_portal_id = JSON.parse(response.body)['portal']['id']

      # Get original portal details
      get_portal_via_api(portal_id: original_portal_id, headers: headers)
      original_json = JSON.parse(response.body)
      original_portal = original_json['portal']

      # Clone the portal
      clone_portal_via_api(portal_id: original_portal_id, headers: headers)

      expect(response).to have_http_status(:created)
      clone_json = JSON.parse(response.body)
      cloned_portal = clone_json['portal']

      # Verify cloned portal attributes
      expect(cloned_portal['id']).not_to eq(original_portal_id)
      expect(cloned_portal['name']).to eq("Clone of #{portal_name}")
      expect(cloned_portal['main_portal']).to be false
      expect(cloned_portal['portal_url']).to be_present
      expect(cloned_portal['portal_url']).not_to eq(original_portal['portal_url'])
      expect(cloned_portal['ssl_enabled']).to be true

      # Verify cloned portal has same workspaces
      cloned_workspace_ids = cloned_portal['workspaces']&.map { |w| w['display_id'] || w['id'] } || []
      original_workspace_ids = original_portal['workspaces']&.map { |w| w['display_id'] || w['id'] } || []
      expect(cloned_workspace_ids.sort).to eq(original_workspace_ids.sort)

      # Verify cloned portal has copied configs
      expect(cloned_portal['configs']).to be_present
      expect(cloned_portal['configs']['anonymous_tickets']).to eq(original_portal['configs']['anonymous_tickets'])
      expect(cloned_portal['configs']['signup_link']).to eq(original_portal['configs']['signup_link'])

      # Verify cloned portal can be retrieved
      cloned_portal_id = cloned_portal['id']
      get_portal_via_api(portal_id: cloned_portal_id, headers: headers)
      expect(response).to have_http_status(:ok)
      verify_json = JSON.parse(response.body)
      expect(verify_json['portal']['id']).to eq(cloned_portal_id)
      expect(verify_json['portal']['name']).to eq("Clone of #{portal_name}")
    end

    it 'clones portal with specific workspaces', testID: 'TC-61801268' do
      workspace = account.workspaces.create(
        name: "Test Workspace #{SecureRandom.hex(4)}",
        account_id: account.id,
        state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:legal]
      )

      portal_name = "Workspace Portal #{SecureRandom.hex(4)}"
      original_payload = portal_payload_for_specific_workspaces(
        portal_name: portal_name,
        workspace_ids: [workspace.display_id],
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: original_payload)
      expect(response).to have_http_status(:created)
      original_portal_id = JSON.parse(response.body)['portal']['id']

      # Clone the portal
      clone_portal_via_api(portal_id: original_portal_id, headers: headers)

      expect(response).to have_http_status(:created)
      clone_json = JSON.parse(response.body)
      cloned_portal = clone_json['portal']

      # Verify cloned portal has same workspace
      cloned_workspace_ids = cloned_portal['workspaces']&.map { |w| w['display_id'] || w['id'] } || []
      expect(cloned_workspace_ids).to include(workspace.display_id)
    end

    it 'clones portal with custom configs', testID: 'TC-61801268' do
      portal_name = "Config Portal #{SecureRandom.hex(4)}"
      original_payload = portal_payload_for_all_workspaces(
        portal_name: portal_name,
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )

      create_portal_via_api(headers: headers, payload: original_payload)
      expect(response).to have_http_status(:created)
      original_portal_id = JSON.parse(response.body)['portal']['id']

      # Update original portal with custom configs
      update_payload = {
        portal: {
          name: portal_name,
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
          configs: {
            anonymous_tickets: false,
            signup_link: false,
            open_solutions: true
          }
        }
      }
      update_portal_via_api(portal_id: original_portal_id, headers: headers, payload: update_payload)
      expect(response).to have_http_status(:ok)

      # Clone the portal
      clone_portal_via_api(portal_id: original_portal_id, headers: headers)

      expect(response).to have_http_status(:created)
      clone_json = JSON.parse(response.body)
      cloned_portal = clone_json['portal']

      # Verify cloned portal has copied configs
      expect(cloned_portal['configs']['anonymous_tickets']).to be false
      expect(cloned_portal['configs']['signup_link']).to be false
      expect(cloned_portal['configs']['open_solutions']).to be true
    end

    it 'returns error when trying to clone non-existent portal', testID: 'TC-61801268' do
      non_existent_id = 999999
      clone_portal_via_api(portal_id: non_existent_id, headers: headers)

      expect(response).to have_http_status(:not_found)
    end

    it 'cloned portal appears in portals list', testID: 'TC-61801268' do
      portal_name = "List Portal #{SecureRandom.hex(4)}"
      original_payload = portal_payload_for_all_workspaces(
        portal_name: portal_name,
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: original_payload)
      expect(response).to have_http_status(:created)
      original_portal_id = JSON.parse(response.body)['portal']['id']

      # Clone the portal
      clone_portal_via_api(portal_id: original_portal_id, headers: headers)
      expect(response).to have_http_status(:created)
      cloned_portal_id = JSON.parse(response.body)['portal']['id']

      # Verify cloned portal appears in list
      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      list_json = JSON.parse(response.body)
      portal_ids = list_json['portals'].map { |p| p['id'] }
      expect(portal_ids).to include(original_portal_id)
      expect(portal_ids).to include(cloned_portal_id)
    end

    it 'returns error when portal limit is reached during clone', testID: 'TC-61801268' do
      with_subscription_active_for_portal_limits do
        # Get current portal count
        current_portal_count = account.portals.count
        portal_limit = current_portal_count

        # Set portal limit to current count (so we're at the limit)
        make_account_current do |current_account|
          current_account.account_additional_settings.additional_settings[:max_workspaces_limit] = portal_limit
          current_account.account_additional_settings.save
        end

        # Verify we're at the limit
        expect(account.portals.count).to eq(portal_limit)

        allow_any_instance_of(PortalsController).to receive(:new_portal).and_return(account.portals.build)

        # Get a portal to clone
        list_portals_via_api(headers: headers)
        expect(response).to have_http_status(:ok)
        portals_json = JSON.parse(response.body)
        portal_to_clone = portals_json['portals'].first
        portal_id = portal_to_clone['id']

        # Try to clone when limit is reached
        clone_portal_via_api(portal_id: portal_id, headers: headers)

        expect(response).to have_http_status(:bad_request)

        json = JSON.parse(response.body)
        expect(json).to have_key('errors')
        expect(json['errors']).to be_an(Array)
        expect(json['errors'].first).to have_key('code')
        expect(json['errors'].first['code']).to eq('invalid_value')
        expect(json['errors'].first['message']).to include("You've reached the maximum limit of #{portal_limit} portals")
      end
    end
  end

  # Test Case: Verify portal URL format validation (Helpdesk::HOST restriction) on create
  describe 'Verify portal URL format validation (Helpdesk::HOST restriction) on create' do

    it 'returns bad request when updating portal_url to end with Helpdesk::HOST and feature is not included', testID: 'TC-portal-url-validation-itsm-feature-off-update' do
      make_account_current do |acc|
        acc.features.multiple_portals_itsm.destroy if acc.features_included?(:multiple_portals_itsm)
        acc.enable_esm_multiple_portals_itsm! unless acc.esm_multiple_portals_itsm?
        acc.features.msp_plugin.destroy if acc.features_included?(:msp_plugin)
        acc.clear_account_features_cache
      end
      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)
      portals_json = JSON.parse(response.body)
      portal = portals_json['portals'].first
      skip 'No portal exists' unless portal
      portal_id = portal['id']
      base_host = Helpdesk::HOST[Rails.env.to_sym]
      invalid_portal_url = "subdomain.#{base_host}"
      update_payload = {
        portal: {
          name: portal['name'],
          portal_url: invalid_portal_url,
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
          workspace_display_ids: [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID]
        }
      }
      update_portal_via_api(portal_id: portal_id, headers: headers, payload: update_payload)
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json).to have_key('errors')
      expect(json['errors']).to be_an(Array)
      expect(json['errors'].first).to have_key('code')
      expect(json['errors'].first['code']).to eq('invalid_value')
    end

    it 'allows portal_url ending with Helpdesk::HOST when feature is included', testID: 'TC-portal-url-validation-itsm-feature-on' do
      base_host = Helpdesk::HOST[Rails.env.to_sym]
      invalid_portal_url = "subdomain.#{base_host}"
      payload = portal_payload_for_all_workspaces(
        portal_name: "Feature Portal #{SecureRandom.hex(4)}",
        portal_url: invalid_portal_url
      )
      create_portal_via_api(headers: headers, payload: payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      portal_url_from_response = json.dig('portal', 'portal_url').to_s.gsub(%r{^https?://}, '')
      expect(portal_url_from_response).to eq(invalid_portal_url)
    end

    it 'creates portal successfully when portal_url does not end with Helpdesk::HOST', testID: 'TC-portal-url-validation-valid-url' do
      valid_portal_url = "#{SecureRandom.hex(4)}.example.com"
      payload = portal_payload_for_all_workspaces(
        portal_name: "Valid URL Portal #{SecureRandom.hex(4)}",
        portal_url: valid_portal_url
      )
      create_portal_via_api(headers: headers, payload: payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      portal_url_from_response = json.dig('portal', 'portal_url').to_s.gsub(%r{^https?://}, '')
      expect(portal_url_from_response).to eq(valid_portal_url)
    end
  end

  # Portal URL: create with blank (generated URL), update with CNAME allowed; edit to matched (auto-generated) URL not allowed; other CNAME allowed
  describe 'Portal URL generated pattern and CNAME edit validation' do

    it 'allows create with blank portal_url (generated URL) then update to custom CNAME', testID: 'TC-portal-url-create-blank-update-cname' do
      portal_name = "CNAME Edit Portal #{SecureRandom.hex(4)}"
      payload = portal_payload_for_all_workspaces(portal_name: portal_name)
      create_portal_via_api(headers: headers, payload: payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      portal_id = json.dig('portal', 'id')
      expect(json.dig('portal', 'portal_url')).to be_present

      custom_cname = "#{SecureRandom.hex(4)}.example.com"
      update_payload = {
        portal: {
          name: portal_name,
          portal_url: custom_cname,
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
          workspace_display_ids: [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID]
        }
      }
      update_portal_via_api(portal_id: portal_id, headers: headers, payload: update_payload)
      expect(response).to have_http_status(:ok)
      updated = JSON.parse(response.body)
      portal_url_from_response = updated.dig('portal', 'portal_url').to_s.gsub(%r{^https?://}, '')
      expect(portal_url_from_response).to eq(custom_cname)
    end

    it 'does not allow update to URL that matches auto-generated pattern (same base domain)', testID: 'TC-portal-url-edit-matched-not-allowed' do
      current_account = make_account_current
      portal_name = 'Support Portal'
      custom_url = "#{SecureRandom.hex(4)}.example.com"
      payload = portal_payload_for_all_workspaces(portal_name: portal_name, portal_url: custom_url)
      create_portal_via_api(headers: headers, payload: payload)
      expect(response).to have_http_status(:created)
      portal_id = JSON.parse(response.body).dig('portal', 'id')

      # Build URL that matches generated pattern: sanitized_name-account_domain.base_domain
      sanitized = portal_name.gsub(/[^a-zA-Z0-9\-_]/, '').dasherize.slice(0, 25).downcase
      account_domain = current_account.domain.to_s.downcase
      helpdesk_host = Helpdesk::HOST[Rails.env.to_sym]
      matched_url = "#{sanitized}-#{account_domain}.#{helpdesk_host}"

      update_payload = {
        portal: {
          name: portal_name,
          portal_url: matched_url,
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
          workspace_display_ids: [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID]
        }
      }
      update_portal_via_api(portal_id: portal_id, headers: headers, payload: update_payload)
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json).to have_key('errors')
      expect(json['errors']).to be_an(Array)
      messages = json['errors'].map { |e| e['message'].to_s }.join(' ')
      expect(messages).to include('auto-generated')
    end

    it 'allows update to other CNAME (custom URL not matching generated pattern)', testID: 'TC-portal-url-edit-other-cname-allowed' do
      portal_name = "Other CNAME Portal #{SecureRandom.hex(4)}"
      first_cname = "#{SecureRandom.hex(4)}.example.com"
      payload = portal_payload_for_all_workspaces(portal_name: portal_name, portal_url: first_cname)
      create_portal_via_api(headers: headers, payload: payload)
      expect(response).to have_http_status(:created)
      portal_id = JSON.parse(response.body).dig('portal', 'id')

      other_cname = "#{SecureRandom.hex(4)}.example.com"
      update_payload = {
        portal: {
          name: portal_name,
          portal_url: other_cname,
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
          workspace_display_ids: [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID]
        }
      }
      update_portal_via_api(portal_id: portal_id, headers: headers, payload: update_payload)
      expect(response).to have_http_status(:ok)
      updated = JSON.parse(response.body)
      portal_url_from_response = updated.dig('portal', 'portal_url').to_s.gsub(%r{^https?://}, '')
      expect(portal_url_from_response).to eq(other_cname)
    end
  end

  describe 'User portal mappings with specific users conditions' do
    before do
      allow(SidekiqWorker).to receive(:enqueue_in) { |_delay, klass, params| SidekiqWorker.enqueue(klass, params) }

      make_account_current do |acc|
        acc.features.whitelisted_ips.destroy if acc.features_included?(:whitelisted_ips)
        acc.clear_account_features_cache
      end
      allow_any_instance_of(Portal).to receive(:whitelisted_ip).and_return(nil)
    end

    def ensure_freshid_portal_id!(portal, seed:)
      preferences = (portal.preferences || {}).deep_dup
      preferences['freshid_portal'] ||= {}
      preferences['freshid_portal']['portal_id'] ||= seed
      portal.update_column(:preferences, preferences)
    end

    def setup_portal_mapping_email_capture!
      @mock_smtp = MockSmtp.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
      allow(Mail).to receive(:delivery_method).and_return(@mock_smtp)
      @portal_mapping_email_perform_deliveries = ActionMailer::Base.perform_deliveries
      ActionMailer::Base.perform_deliveries = true
    end

    def specific_portal_update_payload(condition_config)
      {
        portal: {
          name: "Specific Users Portal Updated #{SecureRandom.hex(4)}",
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
          workspace_display_ids: [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID],
          login_config: { type: 'specific', configs: condition_config }
        }
      }
    end

    def create_specific_users_portal_for_mapping_test
      payload = portal_payload_for_all_workspaces(
        portal_name: "Specific Users Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: payload)
      expect(response).to have_http_status(:created)
      portal_id = JSON.parse(response.body).dig('portal', 'id')

      portal = Portal.find_by(id: portal_id)
      ensure_freshid_portal_id!(portal, seed: "fid-portal-#{portal_id}")
      portal_id
    end

    def create_and_update_specific_portal(condition_config, capture_email: false)
      portal_id = create_specific_users_portal_for_mapping_test
      setup_portal_mapping_email_capture! if capture_email

      Sidekiq::Testing.inline! do
        update_portal_via_api(
          portal_id: portal_id,
          headers: headers,
          payload: specific_portal_update_payload(condition_config)
        )
      end
      expect(response).to have_http_status(:ok)
      portal_id
    end

    def clear_user_portal_mappings_enqueue_lock!(portal_id)
      BaseRedis.remove_key("user_portal_mappings:enqueue:#{account.id}:#{portal_id}")
    end

    it 'playgod user retention', testID: 'TC-61807454, TC-61807475' do
      playgod_user = setup_admin_with_play_god
      playgod_user.update_column(:freshid_user_id, "fid-playgod-#{SecureRandom.hex(4)}")

      freshid_sync_calls = []
      allow_any_instance_of(User).to receive(:sync_portal_mappings_with_freshid).and_wrap_original do |original, *args|
        current_user = original.receiver
        freshid_sync_calls << { user_id: current_user.id, args: args }
        original.call(*args)
      end
      search_sync_user_ids = []
      allow_any_instance_of(User).to receive(:sync_portal_mappings_with_search_service).and_wrap_original do |original, *args|
        current_user = original.receiver
        search_sync_user_ids << current_user.id
        original.call(*args)
      end

      # Main portal can be updated only after a second portal exists.
      second_portal_payload = portal_payload_for_all_workspaces(
        portal_name: "Secondary Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: second_portal_payload)
      expect(response).to have_http_status(:created)

      second_portal_id = JSON.parse(response.body).dig('portal', 'id')
      second_portal = Portal.find_by(id: second_portal_id)
      account = second_portal&.account
      main_portal = account&.main_portal
      expect(main_portal).to be_present
      ensure_freshid_portal_id!(main_portal, seed: "fid-main-portal-#{main_portal.id}")

      # Playgod user is generally an agent; this condition excludes agents.
      condition_config = {
        all: [{ name: 'helpdesk_agent', operator: 'is', value: 'false', evaluate_on: 'user' }]
      }
      main_portal_update_payload = {
        portal: {
          name: main_portal.name,
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
          workspace_display_ids: [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID],
          login_config: {
            type: 'specific',
            configs: condition_config
          }
        }
      }

      Sidekiq::Testing.inline! do
        update_portal_via_api(portal_id: main_portal.id, headers: headers, payload: main_portal_update_payload)
      end
      expect(response).to have_http_status(:ok)

      playgod_mapping = UserPortalMapping.find_by(account_id: account.id, user_id: playgod_user.id)
      expect(Array(playgod_mapping&.portal_ids).map(&:to_i)).to include(main_portal.id)
      expect(search_sync_user_ids).to include(playgod_user.id)
      expect(freshid_sync_calls).to include(
        hash_including(
          user_id: playgod_user.id,
          args: [array_including(hash_including(id: main_portal.preferences.dig('freshid_portal', 'portal_id').to_s))]
        )
      )
    end

    it 'usertype based condition', testID: 'TC-61807415, TC-61807418, TC-61807419, TC-61807420, TC-61807442, TC-61807443' do
      requester = add_new_user(
        account,
        email: "requester.#{SecureRandom.hex(4)}@example.com",
        freshid_user_id: "fid-requester-#{SecureRandom.hex(4)}"
      )
      agent = add_new_user(
        account,
        email: "agent.#{SecureRandom.hex(4)}@example.com",
        helpdesk_agent: true,
        freshid_user_id: "fid-agent-#{SecureRandom.hex(4)}"
      )
      freshid_synced_user_ids = []
      allow(UserPortalMappings::FreshidSyncService).to receive(:call).and_wrap_original do |original, *args, **kwargs|
        params = kwargs.presence || args.first || {}
        add_entries = Array(params[:add_entries])
        freshid_synced_user_ids.concat(add_entries.map { |entry| (entry[:id] || entry[:user_id]).to_s })
        original.call(*args, **kwargs)
      end
      search_sync_user_ids = []
      allow_any_instance_of(User).to receive(:sync_portal_mappings_with_search_service) do |current_user, *_args|
        search_sync_user_ids << current_user.id
        true
      end

      condition_config = {
        all: [{ name: 'helpdesk_agent', operator: 'is', value: 'false', evaluate_on: 'user' }]
      }
      portal_id = create_and_update_specific_portal(condition_config)

      requester_mapping = UserPortalMapping.find_by(account_id: account.id, user_id: requester.id)
      agent_mapping = UserPortalMapping.find_by(account_id: account.id, user_id: agent.id)

      expect(Array(requester_mapping&.portal_ids).map(&:to_i)).to include(portal_id)
      expect(Array(agent_mapping&.portal_ids).map(&:to_i)).not_to include(portal_id)
      expect(freshid_synced_user_ids).to include(requester.freshid_user_id.to_s)
      expect(freshid_synced_user_ids).not_to include(agent.freshid_user_id.to_s)
      expect(search_sync_user_ids).to include(requester.id)
      expect(search_sync_user_ids).to include(agent.id)
    end

    it 'email domain and job title condition', testID: 'TC-61807538, TC-61807422, TC-61807446, TC-61807498' do
      test_user = add_new_user(
        account,
        email: 'user@acmecorp.com',
        job_title: 'Senior Manager',
        freshid_user_id: "fid-manager-#{SecureRandom.hex(4)}"
      )

      condition_config = {
        all: [
          {
            name: 'email_domain',
            operator: 'includes',
            value: ['acmecorp.com'],
            evaluate_on: 'user',
            lhs_field_type: 'listArray'
          },
          {
            name: 'job_title',
            operator: 'contains',
            value: 'Manager',
            evaluate_on: 'user'
          }
        ]
      }
      portal_id = create_and_update_specific_portal(condition_config)
      test_user_mapping = UserPortalMapping.find_by(account_id: account.id, user_id: test_user.id)
      expect(Array(test_user_mapping&.portal_ids).map(&:to_i)).to include(portal_id)
    end

    it 'custom field and department condition', testID: 'TC-61807510, TC-61807504' do
      office_field = create_contact_field(
        cf_params(
          type: 'dropdown',
          field_type: 'custom_dropdown',
          label: "Office #{SecureRandom.hex(3)}",
          custom_field_choices_attributes: [
            { value: 'New York', position: 1, _destroy: 0 },
            { value: 'London', position: 2, _destroy: 0 }
          ]
        )
      )
      it_department = account.departments.find_by(name: 'IT') || account.departments.first
      expect(it_department).to be_present
      eligible_user = add_new_user(
        account,
        email: "office-it.#{SecureRandom.hex(4)}@example.com",
        freshid_user_id: "fid-office-it-#{SecureRandom.hex(4)}",
        department_users_attributes: { department_id: it_department.id }
      )
      eligible_user.update!(
        custom_field: {
          office_field.name => 'New York'
        }
      )
      condition_config = {
        all: [
          { name: office_field.name, operator: 'is', value: 'New York', evaluate_on: 'user' },
          {
            name: 'department_ids',
            operator: 'includes',
            value: [it_department.id],
            evaluate_on: 'user'
          }
        ]
      }
      portal_id = create_and_update_specific_portal(condition_config)

      eligible_mapping = UserPortalMapping.find_by(account_id: account.id, user_id: eligible_user.id)
      expect(Array(eligible_mapping&.portal_ids).map(&:to_i)).to include(portal_id)
    end

    it 'sends portal_user_mapping_success email to the current admin after worker completes',
       testID: 'TC-portal-user-mapping-success-email' do
      condition_config = {
        all: [{ name: 'helpdesk_agent', operator: 'is', value: 'false', evaluate_on: 'user' }]
      }
      portal_id = create_and_update_specific_portal(condition_config, capture_email: true)

      portal = Portal.find(portal_id)
      expected_subject = I18n.t('mailer_notifier.portal_user_mapping_success.subject')
      mapping_mail = @mock_smtp.delivered_mails.find do |mail|
        Array(mail.to).map(&:to_s).include?(user.email) && mail.subject.to_s == expected_subject.to_s
      end
      expect(mapping_mail).to be_present
      expect(mapping_mail.to).to include(user.email)

      body = mapping_mail.html_part&.body&.to_s.presence || mapping_mail.body.to_s
      expect(body).to include(portal.name)
      expect(body).to include(portal.full_url)
    ensure
      @mock_smtp&.clear_mails
      ActionMailer::Base.perform_deliveries = @portal_mapping_email_perform_deliveries if defined?(@portal_mapping_email_perform_deliveries)
    end
  end
end
