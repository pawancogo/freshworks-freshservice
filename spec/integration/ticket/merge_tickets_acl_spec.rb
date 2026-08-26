# frozen_string_literal: true

require 'integration_spec_helper'

# Request spec for API v2 merge tickets - Part 2: Access Control
# Converted from freshservice_automation/spec/ESM/API_V2/Tickets/merge_tickets_spec.rb
RSpec.describe 'API v2 Merge Tickets - Access Control', type: :request do
  include Integration::Core::TicketApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::UserManagement::RequesterApiHelper

  before_all do
    @account = make_account_current
    @agent_user = @account.users.find_by!(email: 'sample@freshservice.com')
  end

  let(:agent_user) { @agent_user }

  # Public v2 API headers (Basic Auth)
  let(:headers) { json_api_headers(agent_user, host: @account.full_domain) }

  # Private API headers (Cookie Auth) for creating roles, agents, groups
  let(:cookie_headers) do
    {
      'HTTP_COOKIE' => generate_cookie(agent_user),
      'Content-Type' => 'application/json'
    }
  end

  let(:target_ticket) do
    create_ticket!(headers: headers, email: agent_user.email, subject: "Target #{SecureRandom.hex(4)}")
  end

  let(:source_ticket1) do
    create_ticket!(headers: headers, email: agent_user.email, subject: "Source1 #{SecureRandom.hex(4)}")
  end

  before do
    @account.make_current
    host! @account.full_domain
  end

  after do
    Sidekiq::Worker.clear_all
  end

  describe 'POST /api/v2/merge-tickets' do
    it 'returns 403 when agent lacks merge privilege', testID: '61654520' do
      role_json = create_role(
        name: "no_merge_#{SecureRandom.hex(4)}",
        role_type: 2,
        privileges: %w[manage_tickets edit_ticket_properties],
        headers: cookie_headers
      )
      restricted_role_id = role_json.dig('role', 'id')

      restricted_user = create_and_activate_agent_user(
        headers: cookie_headers,
        roles: [{ role_id: restricted_role_id, assignment_scope: 'entire_helpdesk' }]
      )
      restricted_headers = json_api_headers(restricted_user, host: @account.full_domain)

      json = merge_tickets(target_id: target_ticket['id'],
                           source_ids: [source_ticket1['id']],
                           headers: restricted_headers)

      expect(response).to have_http_status(:forbidden)
      expect(json['code']).to eq('access_denied')
    end

    it 'restricts merge to own tickets for assigned_items scope agent', testID: '61654521' do
      # Create role via API
      role_json = create_role(
        name: "merge_#{SecureRandom.hex(4)}",
        role_type: 2,
        privileges: %w[manage_tickets edit_ticket_properties merge_or_split_ticket],
        headers: cookie_headers
      )
      merge_role_id = role_json.dig('role', 'id')

      # Create agent via API with assigned_items scope
      restricted_agent = create_and_activate_agent_user(
        headers: cookie_headers,
        roles: [{ role_id: merge_role_id, assignment_scope: 'assigned_items' }]
      )
      agent_headers = json_api_headers(restricted_agent, host: @account.full_domain)

      # Create unassigned tickets using admin email (avoid creating requesters)
      unassigned_target = create_ticket!(headers: headers, email: agent_user.email, subject: "Unassigned target #{SecureRandom.hex(4)}")
      unassigned_source = create_ticket!(headers: headers, email: agent_user.email, subject: "Unassigned source #{SecureRandom.hex(4)}")

      json = merge_tickets(target_id: unassigned_target['id'],
                           source_ids: [unassigned_source['id']],
                           headers: agent_headers)

      expect(response).to have_http_status(:bad_request)
      expect(json['errors']).to be_an(Array)
      expect(json['errors'].find { |e| e['field'] == 'target_tickets' }).to be_present
      expect(json['errors'].find { |e| e['field'] == 'source_tickets' }).to be_present

      # Create tickets assigned to the restricted agent (reuse admin email)
      own_target = create_ticket!(
        headers: headers,
        email: agent_user.email,
        subject: "Own target #{SecureRandom.hex(4)}",
        responder_id: restricted_agent.id
      )
      own_source = create_ticket!(
        headers: headers,
        email: agent_user.email,
        subject: "Own source #{SecureRandom.hex(4)}",
        responder_id: restricted_agent.id
      )

      Sidekiq::Testing.inline! do
        merge_tickets(target_id: own_target['id'],
                      source_ids: [own_source['id']],
                      headers: agent_headers)
      end

      expect(response).to have_http_status(:ok)
    end

    it 'restricts merge to group tickets for member_groups scope agent', testID: '61654522' do
      # Create group via v2 API
      group_response = create_agent_group_v2(name: "merge_grp_#{SecureRandom.hex(4)}", headers: headers)
      group_id = group_response.dig('group', 'id')

      # Create role via API
      role_json = create_role(
        name: "merge_member_#{SecureRandom.hex(4)}",
        role_type: 2,
        privileges: %w[manage_tickets edit_ticket_properties merge_or_split_ticket],
        headers: cookie_headers
      )
      merge_role_id = role_json.dig('role', 'id')

      # Create agent via API with member_groups scope and group membership
      restricted_agent = create_and_activate_agent_user(
        headers: cookie_headers,
        roles: [{ role_id: merge_role_id, assignment_scope: 'member_groups' }],
        group_ids: [group_id]
      )
      agent_headers = json_api_headers(restricted_agent, host: @account.full_domain)

      # Create ungrouped tickets using admin email (avoid creating requesters)
      ungrouped_target = create_ticket!(headers: headers, email: agent_user.email, subject: "Ungrouped target #{SecureRandom.hex(4)}")
      ungrouped_source = create_ticket!(headers: headers, email: agent_user.email, subject: "Ungrouped source #{SecureRandom.hex(4)}")

      json = merge_tickets(target_id: ungrouped_target['id'],
                           source_ids: [ungrouped_source['id']],
                           headers: agent_headers)

      expect(response).to have_http_status(:bad_request)
      expect(json['errors']).to be_an(Array)
      expect(json['errors'].find { |e| e['field'] == 'target_tickets' }).to be_present
      expect(json['errors'].find { |e| e['field'] == 'source_tickets' }).to be_present

      # Create grouped tickets (reuse admin email)
      group_target = create_ticket!(
        headers: headers,
        email: agent_user.email,
        subject: "Group target #{SecureRandom.hex(4)}",
        group_id: group_id
      )
      group_source = create_ticket!(
        headers: headers,
        email: agent_user.email,
        subject: "Group source #{SecureRandom.hex(4)}",
        group_id: group_id
      )

      Sidekiq::Testing.inline! do
        merge_tickets(target_id: group_target['id'],
                      source_ids: [group_source['id']],
                      headers: agent_headers)
      end

      expect(response).to have_http_status(:ok)
    end
  end
end
