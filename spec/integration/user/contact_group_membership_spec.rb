# frozen_string_literal: true

# MSP Contact Group Membership Integration Test
#
# Verifies that in an MSP account (cloud_type: msp): creating a contact,
# creating a contact group (requester group), and adding the contact to the
# group via API results in the contact being correctly associated with the
# contact group.
#
# Uses the seeded MSP account (msp: true) created via Signup with account_mode: 'msp'.
#
RSpec.describe 'MSP Contact Group Membership', type: :request do
  include Integration::UserManagement::RequesterApiHelper
  include Integration::UserManagement::RequesterGroupApiHelper
  include Integration::WorkspaceApiHelper

  let(:user) { @account.account_managers.first }
  let(:headers) { {} }

  before do
    @account.make_current # Required for multi-tenant correctness when operating against @account
  end

  describe 'contact associated to contact group in MSP mode', msp: true do
    it 'creates contact, contact group, adds contact to group, and verifies association', testID: '-' do
      headers['HTTP_COOKIE'] = generate_cookie(user)

      # MSP contacts require belongs_to_workspace_ids (client association)
      data = list_workspaces(headers: headers)
      workspaces = data.is_a?(Array) ? data : (data&.dig('workspaces') || [])
      workspace_id = workspaces
                       .find { |w| w["id"] == Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
                       &.dig("metadata", "location", "workspace_id")

      # ── Step 1: Create a contact (requester) via API ──

      contact = create_requester!(headers: headers, belongs_to_workspace_ids: [workspace_id])
      contact_id = contact['id']

      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      expect(contact_id).to be_present
      expect(contact['first_name']).to be_present
      expect(contact['primary_email']).to be_present

      # ── Step 2: Create a contact group (requester group) via API ──

      group_name = "Contact Group #{SecureRandom.hex(4)}"
      group_description = 'MSP contact group for integration test'

      create_requester_group(name: group_name, description: group_description, headers: headers)

      expect(response).to have_http_status(:ok)
      group_json = parsed_response['requester_group']
      group_id = group_json['id']

      expect(group_id).to be_present
      expect(group_json['name']).to eq(group_name)
      expect(group_json['description']).to eq(group_description)

      # ── Step 3: Add the contact to the contact group via API ──

      add_requester_to_group(id: group_id, requester_id: contact_id, headers: headers)

      expect(response).to have_http_status(:ok)

      # ── Step 4: Verify the contact is associated with the contact group ──

      list_requester_group_members(id: group_id, headers: headers)

      expect(response).to have_http_status(:ok)
      members_data = parsed_response
      requesters = members_data['requesters'] || []
      member_ids = requesters.map { |r| r['id'] || r.dig('requester', 'id') }.compact

      expect(member_ids).to include(contact_id),
                            "Expected contact #{contact_id} in group members, got: #{member_ids.inspect}"
    end
  end
end
