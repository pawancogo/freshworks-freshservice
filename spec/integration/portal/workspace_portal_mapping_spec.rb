# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Integration tests for Workspace-Portal Mapping
#
# This test suite validates the behavior of workspace-portal mapping rules:
# - New workspaces are automatically mapped to the default support portal
# - Workspaces must be mapped to at least one portal
# - Workspace deletion does not delete the mapped portal
# - Admin is forced to map a workspace when editing a workspace-less portal

RSpec.describe 'API Workspace Portal Mapping', type: :request do

  include Integration::WorkspaceApiHelper
  include PortalApiHelpers

  let(:user) { User.find_by(email: 'sample@freshservice.com') }

  let(:headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(user)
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

  # ---------------------------------------------------------------------------
  # Helper: remove global workspace mapping from the main portal so that
  # associate_default_portal creates per-workspace direct mappings instead.
  # Also ensures every existing visible workspace keeps a direct mapping.
  # ---------------------------------------------------------------------------
  def setup_specific_workspace_portal_mappings
    account = make_account_current
    main_portal = account.main_portal

    # Remove the global ("all workspaces") mapping
    WorkspaceSharedSetting.where(
      account_id: account.id,
      workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
      setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
      setting_id: main_portal.id
    ).delete_all

    # Ensure every existing non-global workspace has a direct mapping
    account.workspaces.visible.each do |ws|
      next if ws.global_workspace?

      WorkspaceSharedSetting.find_or_create_by!(
        account_id: account.id,
        workspace_id: ws.display_id,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: main_portal.id
      ) { |s| s.created_by = user.id }
    end
  end

  # ===========================================================================
  # TC-61803890 – Single portal account: new workspace maps to default portal
  # ===========================================================================
  describe 'TC-61803890: New workspace maps to default portal in single portal account' do
    before do
      setup_specific_workspace_portal_mappings
    end

    it 'automatically maps newly created workspace to the default support portal', testID: 'TC-61803890' do
      workspace_name = "SinglePortal WS #{SecureRandom.hex(4)}"
      account = make_account_current

      # Step 1-5: Create a new workspace
      create_workspace(headers: headers, name: workspace_name, template_type: 'legal', state: 'active', primary: false)

      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      workspace_data = JSON.parse(response.body)

      # Step 6: Verify workspace created successfully
      expect(workspace_data).to be_present
      expect(workspace_data['name']).to eq(workspace_name)

      workspace_display_id = workspace_data['id']
      main_portal = account.main_portal

      get_workspace(id: workspace_display_id, headers: headers)
      expect(response).to have_http_status(:ok)
      workspace_data = JSON.parse(response.body)['workspace']

      # Step 7: Verify workspace is mapped to the default support portal
      expect(workspace_data['support_portal_ids']).to be_an(Array)
      expect(workspace_data['support_portal_ids']).to include(main_portal.id)

      expect(workspace_data['support_portals']).to be_an(Array)
      portal_names = workspace_data['support_portals'].map { |p| p['name'] }
      expect(portal_names).to include(main_portal.name)
    end
  end

  # ===========================================================================
  # TC-61803891 – Multi portal account: new workspace maps to default portal
  # ===========================================================================
  describe 'TC-61803891: New workspace maps to default portal in multi portal account' do
    it 'maps newly created workspace to default portal even with multiple portals', testID: 'TC-61803891' do
      # Step 1: Create an additional (non-default) portal
      account = make_account_current
      second_portal_name = "Second Portal #{SecureRandom.hex(4)}"
      second_portal_url  = "#{SecureRandom.hex(4)}.example.com"
      payload = portal_payload_for_all_workspaces(
        portal_name: second_portal_name,
        portal_url: second_portal_url
      )
      create_portal_via_api(headers: headers, payload: payload)
      expect(response).to have_http_status(:created)

      # Remove global mapping from main portal so direct mapping is created
      setup_specific_workspace_portal_mappings

      # Step 2-5: Create a new workspace
      workspace_name = "MultiPortal WS #{SecureRandom.hex(4)}"
      create_workspace(headers: headers, name: workspace_name, template_type: 'legal', state: 'active', primary: false)

      expect(response).to have_http_status(:created)

      workspace_data = JSON.parse(response.body)

      # Step 6: Verify workspace created successfully
      expect(workspace_data).to be_present
      expect(workspace_data['name']).to eq(workspace_name)

      workspace_display_id = workspace_data['id']
      main_portal = account.main_portal

      get_workspace(id: workspace_display_id, headers: headers)
      expect(response).to have_http_status(:ok)
      workspace_data = JSON.parse(response.body)['workspace']

      # Step 7: Verify workspace is mapped to the default (main) support portal
      expect(workspace_data['support_portal_ids']).to be_an(Array)
      expect(workspace_data['support_portal_ids']).to include(main_portal.id)
    end
  end

  # ===========================================================================
  # TC-61803893 – Workspace must be mapped to at least one portal
  # ===========================================================================
  describe 'TC-61803893: Workspace must be mapped to at least one portal' do
    it 'prevents removing all portals from a workspace via portal update', testID: 'TC-61803893' do
      # Create a workspace that is only mapped to a single non-default portal
      workspace_name = "PortalReq WS #{SecureRandom.hex(4)}"
      account = make_account_current
      create_workspace(headers: headers, name: workspace_name, template_type: 'legal', state: 'active', primary: false)
      expect(response).to have_http_status(:created)

      ws_data = JSON.parse(response.body)
      workspace_display_id = ws_data['id']

      # Create a new portal mapped only to this workspace
      portal_payload = portal_payload_for_specific_workspaces(
        portal_name: "Only Portal #{SecureRandom.hex(4)}",
        workspace_ids: [workspace_display_id],
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      only_portal_id = JSON.parse(response.body)['portal']['id']

      # Update the main portal to specific workspaces, excluding the new workspace
      main_portal = account.main_portal
      other_ws_ids = account.workspaces.visible
                            .where.not(display_id: workspace_display_id)
                            .where.not(template_type: Workspace::TEMPLATE_TYPE[:global])
                            .pluck(:display_id)

      update_payload = {
        portal: {
          name: main_portal.name,
          workspace_display_ids: other_ws_ids,
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC
        }
      }
      update_portal_via_api(portal_id: main_portal.id, headers: headers, payload: update_payload)

      # Now try to unmap the workspace from its only remaining portal
      # This should fail because the workspace would be left without any portal
      unmap_payload = {
        portal: {
          name: 'Only Portal',
          workspace_display_ids: other_ws_ids,
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC
        }
      }
      update_portal_via_api(portal_id: only_portal_id, headers: headers, payload: unmap_payload)

      expect(response).to have_http_status(:bad_request)

      json = JSON.parse(response.body)
      expect(json).to have_key('errors')
      expect(json['errors']).to be_an(Array)
      expect(json['errors']).to satisfy('have a portal-less workspace error') do |errors|
        errors.any? do |error|
          error['message'].include?('will be left without a portal') &&
            error['message'].include?('Map them to a portal first')
        end
      end
    end
  end

  # ===========================================================================
  # TC-61803902 – Workspace deletion does not delete the mapped portal
  # ===========================================================================
  describe 'TC-61803902: Workspace deletion does not delete the mapped portal' do
    it 'portal survives when its only specifically-mapped workspace is archived', testID: 'TC-61803902' do
      # Create a workspace
      workspace_name = "Deletable WS #{SecureRandom.hex(4)}"
      create_workspace(headers: headers, name: workspace_name, template_type: 'legal', state: 'active', primary: false)
      expect(response).to have_http_status(:created)

      ws_data = JSON.parse(response.body)
      ws_display_id = ws_data['id']

      # Create a portal mapped specifically to this workspace
      portal_name = "Survivor Portal #{SecureRandom.hex(4)}"
      portal_payload = portal_payload_for_specific_workspaces(
        portal_name: portal_name,
        workspace_ids: [ws_display_id],
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      surviving_portal_id = JSON.parse(response.body)['portal']['id']

      # Verify workspace appears in the portal's mapped workspaces
      get_portal_via_api(portal_id: surviving_portal_id, headers: headers)
      expect(response).to have_http_status(:ok)
      portal_ws_ids = JSON.parse(response.body)['portal']['workspace_display_ids']
      expect(portal_ws_ids).to include(ws_display_id)

      # Delete (archive) the workspace
      update_workspace(id: ws_display_id, headers: headers, workspace: { state: 'archived' })
      expect(response).to have_http_status(:ok)

      # Verify the portal still exists and is accessible
      get_portal_via_api(portal_id: surviving_portal_id, headers: headers)
      expect(response).to have_http_status(:ok)

      portal_json = JSON.parse(response.body)
      expect(portal_json['portal']['id']).to eq(surviving_portal_id)
      expect(portal_json['portal']['name']).to eq(portal_name)
    end
  end

  # ===========================================================================
  # TC-61803907 – Admin forced to map workspace when editing workspace-less portal
  # ===========================================================================
  describe 'TC-61803907: Admin forced to map workspace when editing workspace-less portal' do
    it 'returns validation error when updating portal with specific but empty workspaces', testID: 'TC-61803907' do
      # Create a portal for all workspaces first
      portal_name = "WS-Less Portal #{SecureRandom.hex(4)}"
      portal_payload = portal_payload_for_all_workspaces(
        portal_name: portal_name,
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      portal_id = JSON.parse(response.body)['portal']['id']

      # Attempt to update the portal with 'specific' workspaces but provide none
      update_payload = {
        portal: {
          name: portal_name,
          workspace_display_ids: [],
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC
        }
      }
      update_portal_via_api(portal_id: portal_id, headers: headers, payload: update_payload)
      expect(response).to have_http_status(:bad_request)

      json = JSON.parse(response.body)
      expect(json).to have_key('errors')
      expect(json['errors']).to be_an(Array)
      expect(json['errors'].first).to have_key('message')
    end

    it 'succeeds when portal is updated with at least one mapped workspace', testID: 'TC-61803907' do
      # Create a portal for all workspaces first
      portal_name = "Fixable Portal #{SecureRandom.hex(4)}"
      portal_payload = portal_payload_for_all_workspaces(
        portal_name: portal_name,
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      account = make_account_current
      create_portal_via_api(headers: headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      portal_id = JSON.parse(response.body)['portal']['id']

      # Pick an existing visible workspace to map
      existing_ws = account.workspaces.visible.where.not(template_type: Workspace::TEMPLATE_TYPE[:global]).first
      skip 'No visible workspace found' unless existing_ws

      # Update the portal with a specific workspace
      update_payload = {
        portal: {
          name: portal_name,
          workspace_display_ids: [existing_ws.display_id],
          mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC
        }
      }
      update_portal_via_api(portal_id: portal_id, headers: headers, payload: update_payload)

      expect(response).to have_http_status(:ok)

      # Verify the workspace is now mapped
      get_portal_via_api(portal_id: portal_id, headers: headers)
      expect(response).to have_http_status(:ok)

      verify_json = JSON.parse(response.body)
      expect(verify_json['portal']['workspace_display_ids']).to include(existing_ws.display_id)
    end
  end
end
