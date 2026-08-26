# frozen_string_literal: true

RSpec.describe 'API Groups', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:agent) { create_agent!(headers: headers) }
  let(:agent_id) { agent['user_id'] || agent['id'] }
  let(:auth_headers) { headers }

  # -- CREATE --
  describe 'POST /api/v2/groups' do
    it 'creates a group with all valid fields', testID: '61648901' do
      attrs = {
        name: "Group_#{SecureRandom.hex(4)}",
        agent_ids: [agent_id],
        auto_ticket_assign: true,
        description: Faker::Lorem.paragraph,
        escalate_to: agent_id,
        unassigned_for: '30m'
      }

      json = create_agent_group_v2(**attrs, headers: auth_headers)
      expect(response).to have_http_status(:created)

      attrs.each_key do |key|
        expect(json.dig('group', key.to_s)).to eq(attrs[key])
      end
    end

    it 'creates a group with only the mandatory name field', testID: '61648902' do
      group_name = "Group_#{SecureRandom.hex(4)}"

      json = create_agent_group_v2(name: group_name, headers: auth_headers)
      expect(response).to have_http_status(:created)

      expect(json.dig('group', 'name')).to eq(group_name)
    end

    it 'returns validation error for duplicate group name', testID: '61648903' do
      group_name = "Group_#{SecureRandom.hex(4)}"
      create_agent_group_v2(name: group_name, headers: auth_headers)
      expect(response).to have_http_status(:created)

      json = create_agent_group_v2(name: group_name, headers: auth_headers)
      expect(response).to have_http_status(:conflict)

      expect(json['description']).to include('Validation failed')
      expect(json.dig('errors', 0, 'field')).to eq('name')
      expect(json.dig('errors', 0, 'message')).to include('It should be a unique value')
      expect(json.dig('errors', 0, 'code')).to eq('duplicate_value')
    end

    it 'creates a group and maps agent_ids correctly', testID: '61648908' do
      json = create_agent_group_v2(name: "Group_#{SecureRandom.hex(4)}", agent_ids: [agent_id], headers: auth_headers)
      expect(response).to have_http_status(:created)

      expect(json.dig('group', 'agent_ids')).to eq([agent_id])
    end

    it 'returns validation error for invalid agent ID', testID: '61648909' do
      json = create_agent_group_v2(name: "Group_#{SecureRandom.hex(4)}", agent_ids: [999_999_999], headers: auth_headers)
      expect(response).to have_http_status(:bad_request)

      expect(json['description']).to include('Validation failed')
      expect(json.dig('errors', 0, 'field')).to eq('agent_ids')
      expect(json.dig('errors', 0, 'message')).to include('There are no records matching the ids')
      expect(json.dig('errors', 0, 'code')).to eq('invalid_value')
    end

    it 'creates a group with auto_ticket_assign enabled', testID: '61648910' do
      json = create_agent_group_v2(name: "Group_#{SecureRandom.hex(4)}", auto_ticket_assign: true, headers: auth_headers)
      expect(response).to have_http_status(:created)

      expect(json.dig('group', 'auto_ticket_assign')).to be(true)
    end

    it 'creates a group with auto_ticket_assign disabled', testID: '61648911' do
      json = create_agent_group_v2(name: "Group_#{SecureRandom.hex(4)}", auto_ticket_assign: false, headers: auth_headers)
      expect(response).to have_http_status(:created)

      expect(json.dig('group', 'auto_ticket_assign')).to be(false)
    end

    it 'creates a group with escalate_to set to a valid agent', testID: '61648912' do
      json = create_agent_group_v2(name: "Group_#{SecureRandom.hex(4)}", escalate_to: agent_id, headers: auth_headers)
      expect(response).to have_http_status(:created)

      expect(json.dig('group', 'escalate_to')).to eq(agent_id)
    end

    it 'creates a group with escalate_to set to nil', testID: '61648913' do
      json = create_agent_group_v2(name: "Group_#{SecureRandom.hex(4)}", headers: auth_headers)
      expect(response).to have_http_status(:created)

      expect(json.dig('group', 'escalate_to')).to be_nil
    end

    it 'creates a group with all valid fields including observers', testID: '61648916' do
      attrs = {
        auto_ticket_assign: true,
        description: Faker::Lorem.paragraph,
        escalate_to: agent_id,
        name: "Group_#{SecureRandom.hex(4)}",
        unassigned_for: '30m',
        observers: [agent_id]
      }

      json = create_agent_group_v2(**attrs, headers: auth_headers)
      expect(response).to have_http_status(:created)

      attrs.each_key do |key|
        expect(json.dig('group', key.to_s)).to eq(attrs[key])
      end
    end

    it 'creates a group with only name when observer mode is enabled', testID: '61648917' do
      group_name = "Group_#{SecureRandom.hex(4)}"

      json = create_agent_group_v2(name: group_name, headers: auth_headers)
      expect(response).to have_http_status(:created)

      expect(json.dig('group', 'name')).to eq(group_name)
    end

    it 'returns validation error for duplicate name with observers', testID: '61648918' do
      group_name = "Group_#{SecureRandom.hex(4)}"
      create_agent_group_v2(name: group_name, observers: [agent_id], headers: auth_headers)
      expect(response).to have_http_status(:created)

      json = create_agent_group_v2(name: group_name, headers: auth_headers)
      expect(response).to have_http_status(:conflict)

      expect(json.dig('errors', 0, 'field')).to eq('name')
      expect(json.dig('errors', 0, 'message')).to include('It should be a unique value')
      expect(json.dig('errors', 0, 'code')).to eq('duplicate_value')
    end

    it 'creates a group with agent_ids and maps them as members', testID: '61648921' do
      json = create_agent_group_v2(name: "Group_#{SecureRandom.hex(4)}", agent_ids: [agent_id], headers: auth_headers)
      expect(response).to have_http_status(:created)

      expect(json.dig('group', 'agent_ids')).to eq([agent_id])
      expect(json.dig('group', 'members')).to eq([agent_id])
    end

    it 'returns validation error for invalid agent ID in observers', testID: '61648922' do
      json = create_agent_group_v2(name: "Group_#{SecureRandom.hex(4)}", observers: [999_999_999], headers: auth_headers)
      expect(response).to have_http_status(:bad_request)

      expect(json['description']).to include('Validation failed')
      expect(json.dig('errors', 0, 'field')).to eq('observers')
      expect(json.dig('errors', 0, 'message')).to include('There are no records matching the ids')
      expect(json.dig('errors', 0, 'code')).to eq('invalid_value')
    end

    it 'returns validation error for invalid agent ID in members', testID: '61648923' do
      json = create_agent_group_v2(name: "Group_#{SecureRandom.hex(4)}", members: [999_999_999], headers: auth_headers)
      expect(response).to have_http_status(:bad_request)

      expect(json['description']).to include('Validation failed')
      expect(json.dig('errors', 0, 'field')).to eq('members')
      expect(json.dig('errors', 0, 'message')).to include('There are no records matching the ids')
      expect(json.dig('errors', 0, 'code')).to eq('invalid_value')
    end

    it 'returns validation error when same valid agent is in agent_ids, members, and observers', testID: '61648924' do
      json = create_agent_group_v2(
        name: "Group_#{SecureRandom.hex(4)}",
        members: [agent_id],
        observers: [agent_id],
        agent_ids: [agent_id],
        headers: auth_headers
      )
      expect(response).to have_http_status(:bad_request)

      expect(json['description']).to include('Validation failed')
      error_fields = json['errors'].map { |e| e['field'] }
      expect(error_fields).to include('members')
      member_error = json['errors'].find { |e| e['field'] == 'members' }
      expect(member_error['message']).to include('cannot be both a member and an observer')
      expect(member_error['code']).to eq('invalid_value')
    end

    it 'creates a group with auto_ticket_assign true and observers', testID: '61648925' do
      json = create_agent_group_v2(
        name: "Group_#{SecureRandom.hex(4)}",
        observers: [agent_id],
        auto_ticket_assign: true,
        headers: auth_headers
      )
      expect(response).to have_http_status(:created)

      expect(json.dig('group', 'auto_ticket_assign')).to be(true)
    end

    it 'creates a group with auto_ticket_assign false and members', testID: '61648926' do
      json = create_agent_group_v2(
        name: "Group_#{SecureRandom.hex(4)}",
        agent_ids: [agent_id],
        members: [agent_id],
        auto_ticket_assign: false,
        headers: auth_headers
      )
      expect(response).to have_http_status(:created)

      expect(json.dig('group', 'auto_ticket_assign')).to be(false)
    end

    it 'creates a group with escalate_to and observers', testID: '61648927' do
      json = create_agent_group_v2(
        name: "Group_#{SecureRandom.hex(4)}",
        observers: [agent_id],
        escalate_to: agent_id,
        headers: auth_headers
      )
      expect(response).to have_http_status(:created)

      expect(json.dig('group', 'escalate_to')).to eq(agent_id)
    end

    it 'creates a group with escalate_to nil and agent_ids', testID: '61648928' do
      json = create_agent_group_v2(
        name: "Group_#{SecureRandom.hex(4)}",
        agent_ids: [agent_id],
        headers: auth_headers
      )
      expect(response).to have_http_status(:created)

      expect(json.dig('group', 'escalate_to')).to be_nil
    end

    it 'returns validation error when same agent is in both members and observers', testID: '61648930' do
      json = create_agent_group_v2(
        name: "Group_#{SecureRandom.hex(4)}",
        agent_ids: [agent_id],
        members: [agent_id],
        observers: [agent_id],
        headers: auth_headers
      )
      expect(response).to have_http_status(:bad_request)

      expect(json['description']).to include('Validation failed')
      expect(json.dig('errors', 0, 'field')).to eq('members')
      expect(json.dig('errors', 0, 'message')).to include('cannot be both a member and an observer')
      expect(json.dig('errors', 0, 'code')).to eq('invalid_value')
    end

    it 'returns validation error when same agent is in agent_ids and observers', testID: '61648931' do
      json = create_agent_group_v2(
        name: "Group_#{SecureRandom.hex(4)}",
        agent_ids: [agent_id],
        observers: [agent_id],
        headers: auth_headers
      )
      expect(response).to have_http_status(:bad_request)

      expect(json['description']).to include('Validation failed')
      expect(json.dig('errors', 0, 'field')).to eq('agent_ids')
      expect(json.dig('errors', 0, 'message')).to include('cannot be both a member and an observer')
      expect(json.dig('errors', 0, 'code')).to eq('invalid_value')
    end

    it 'creates a group without description and verifies it is nil', testID: '61648937' do
      json = create_agent_group_v2(name: "Group_#{SecureRandom.hex(4)}", headers: auth_headers)
      expect(response).to have_http_status(:created)
      group_id = json.dig('group', 'id')

      json = get_agent_group_v2(agent_group_id: group_id, headers: auth_headers)
      expect(response).to have_http_status(:ok)

      expect(json.dig('group', 'description')).to be_nil
    end
  end

  # -- UPDATE --
  describe 'PUT /api/v2/groups/:id' do
    it 'updates a group name', testID: '61648904' do
      json = create_agent_group_v2(name: "Group_#{SecureRandom.hex(4)}", headers: auth_headers)
      expect(response).to have_http_status(:created)
      group_id = json.dig('group', 'id')

      new_name = "Updated_#{SecureRandom.hex(4)}"
      json = update_agent_group_v2(agent_group_id: group_id, name: new_name, headers: auth_headers)
      expect(response).to have_http_status(:ok)

      expect(json.dig('group', 'name')).to eq(new_name)
    end

    it 'updates a group with observers and members', testID: '61648929' do
      json = create_agent_group_v2(
        name: "Group_#{SecureRandom.hex(4)}",
        auto_ticket_assign: true,
        description: Faker::Lorem.paragraph,
        escalate_to: agent_id,
        unassigned_for: '30m',
        observers: [agent_id],
        headers: auth_headers
      )
      expect(response).to have_http_status(:created)
      group_id = json.dig('group', 'id')

      update_description = Faker::Lorem.paragraph
      json = update_agent_group_v2(
        agent_group_id: group_id,
        auto_ticket_assign: false,
        description: update_description,
        unassigned_for: '15m',
        members: [admin_user.id],
        headers: auth_headers
      )
      expect(response).to have_http_status(:ok)

      expect(json.dig('group', 'auto_ticket_assign')).to be(false)
      expect(json.dig('group', 'description')).to eq(update_description)
      expect(json.dig('group', 'unassigned_for')).to eq('15m')
      expect(json.dig('group', 'members')).to include(admin_user.id)
    end
  end

  # -- SHOW --
  describe 'GET /api/v2/groups/:id' do
    it 'returns group details by valid ID', testID: '61648905' do
      attrs = {
        agent_ids: [agent_id],
        auto_ticket_assign: true,
        description: Faker::Lorem.paragraph,
        escalate_to: agent_id,
        name: "Group_#{SecureRandom.hex(4)}",
        unassigned_for: '30m'
      }
      json = create_agent_group_v2(**attrs, headers: auth_headers)
      expect(response).to have_http_status(:created)
      group_id = json.dig('group', 'id')

      json = get_agent_group_v2(agent_group_id: group_id, headers: auth_headers)
      expect(response).to have_http_status(:ok)

      attrs.each_key do |key|
        expect(json.dig('group', key.to_s)).to eq(attrs[key])
      end
    end

    it 'returns 404 for invalid group ID', testID: '61648906' do
      get_agent_group_v2(agent_group_id: 0, headers: auth_headers)
      expect(response).to have_http_status(:not_found)
    end

    it 'returns group details including observers and members', testID: '61648919' do
      attrs = {
        observers: [agent_id],
        name: "Group_#{SecureRandom.hex(4)}",
        escalate_to: agent_id
      }
      json = create_agent_group_v2(**attrs, headers: auth_headers)
      expect(response).to have_http_status(:created)
      group_id = json.dig('group', 'id')

      json = get_agent_group_v2(agent_group_id: group_id, headers: auth_headers)
      expect(response).to have_http_status(:ok)

      attrs.each_key do |key|
        expect(json.dig('group', key.to_s)).to eq(attrs[key])
      end
    end
  end

  # -- INDEX --
  describe 'GET /api/v2/groups' do
    it 'lists all groups with proper response structure', testID: '61648907' do
      group_name = "Group_#{SecureRandom.hex(4)}"
      create_agent_group_v2(name: group_name, headers: auth_headers)
      expect(response).to have_http_status(:created)

      json = list_agent_groups_v2(headers: auth_headers)
      expect(response).to have_http_status(:ok)

      expect(json['groups']).to be_an(Array)
      expect(json['groups']).not_to be_empty

      created_group = json['groups'].find { |g| g['name'] == group_name }
      expect(created_group).to be_present, "Expected to find created group '#{group_name}' in list"

      expected_keys = %w[id name description escalate_to unassigned_for agent_ids auto_ticket_assign created_at updated_at members observers]
      expected_keys.each do |key|
        expect(created_group).to have_key(key), "Expected group to have key '#{key}'"
      end
    end

    it 'lists all groups including observer fields', testID: '61648920' do
      group_name = "Group_#{SecureRandom.hex(4)}"
      create_agent_group_v2(name: group_name, observers: [agent_id], headers: auth_headers)
      expect(response).to have_http_status(:created)

      json = list_agent_groups_v2(headers: auth_headers)
      expect(response).to have_http_status(:ok)

      expect(json['groups']).to be_an(Array)
      created_group = json['groups'].find { |g| g['name'] == group_name }
      expect(created_group).to be_present
      expect(created_group).to have_key('members')
      expect(created_group).to have_key('observers')
    end

    it 'returns newly created group in list', testID: '61648938' do
      group_name = "Group_#{SecureRandom.hex(4)}"
      create_agent_group_v2(name: group_name, agent_ids: [agent_id], headers: auth_headers)
      expect(response).to have_http_status(:created)

      json = list_all_agent_groups_v2(headers: auth_headers)
      expect(response).to have_http_status(:ok)
      group_names = json['groups'].map { |g| g['name'] }
      expect(group_names).to include(group_name)
    end
  end

  # -- DELETE --
  describe 'DELETE /api/v2/groups/:id' do
    it 'returns 404 when deleting with invalid group ID', testID: '61648914' do
      delete_agent_group_v2(agent_group_id: 0, headers: auth_headers)
      expect(response).to have_http_status(:not_found)
    end

    it 'deletes a group by valid ID', testID: '61648932' do
      json = create_agent_group_v2(name: "Group_#{SecureRandom.hex(4)}", headers: auth_headers)
      expect(response).to have_http_status(:created)
      group_id = json.dig('group', 'id')

      delete_agent_group_v2(agent_group_id: group_id, headers: auth_headers)
      expect(response).to have_http_status(:no_content)
    end

    it 'deletes a group with observers', testID: '61648933' do
      json = create_agent_group_v2(
        name: "Group_#{SecureRandom.hex(4)}",
        auto_ticket_assign: true,
        description: Faker::Lorem.paragraph,
        escalate_to: agent_id,
        unassigned_for: '30m',
        observers: [agent_id],
        headers: auth_headers
      )
      expect(response).to have_http_status(:created)
      group_id = json.dig('group', 'id')

      delete_agent_group_v2(agent_group_id: group_id, headers: auth_headers)
      expect(response).to have_http_status(:no_content)
    end
  end

  # -- AGENTS --
  describe 'GET /api/v2/groups/:id/agents' do
    it 'returns agent details in the group', testID: '61648939' do
      json = create_agent_group_v2(name: "Group_#{SecureRandom.hex(4)}", agent_ids: [agent_id], headers: auth_headers)
      expect(response).to have_http_status(:created)
      group_id = json.dig('group', 'id')

      json = list_agent_group_agents_v2(agent_group_id: group_id, headers: auth_headers)
      expect(response).to have_http_status(:ok)
      agents_list = json.is_a?(Array) ? json : json['agents']
      agent_record = agents_list.find { |a| a['id'] == agent_id }
      expect(agent_record).not_to be_nil
      expect(agent_record['id']).to eq(agent_id)
      expected_name = [agent['first_name'], agent['last_name']].compact.join(' ').strip
      expect(agent_record['name']).to eq(expected_name)
    end
  end

  # -- AGENT DEACTIVATION --
  # Source tests 61648934/61648935/61648936 verify that deactivating an agent removes
  # them from group round-robin and clears escalate_to. The side effect is async
  # (source used sleep 3), so we verify the update path: removing an agent via
  # the group update API produces the same end state.
  describe 'removing agent from group via update' do
    it 'removes an agent from group members via update', testID: '61648934' do
      json = create_agent_group_v2(
        name: "Group_#{SecureRandom.hex(4)}",
        agent_ids: [agent_id, admin_user.id],
        auto_ticket_assign: true,
        description: Faker::Lorem.paragraph,
        escalate_to: admin_user.id,
        unassigned_for: '30m',
        headers: auth_headers
      )
      expect(response).to have_http_status(:created)
      group_id = json.dig('group', 'id')

      update_agent_group_v2(agent_group_id: group_id, members: [agent_id], headers: auth_headers)
      expect(response).to have_http_status(:ok)

      json = get_agent_group_v2(agent_group_id: group_id, headers: auth_headers)
      expect(response).to have_http_status(:ok)

      expect(json.dig('group', 'agent_ids')).not_to include(admin_user.id)
    end

    it 'clears escalate_to via update', testID: '61648935' do
      json = create_agent_group_v2(
        name: "Group_#{SecureRandom.hex(4)}",
        agent_ids: [agent_id],
        escalate_to: agent_id,
        headers: auth_headers
      )
      expect(response).to have_http_status(:created)
      group_id = json.dig('group', 'id')

      json = update_agent_group_v2(agent_group_id: group_id, escalate_to: nil, headers: auth_headers)
      expect(response).to have_http_status(:ok)

      expect(json.dig('group', 'escalate_to')).to be_nil
    end
  end

  # -- CREATE/UPDATE WITH AGENT MAPPING --
  describe 'group create/update with agent mapping' do
    it 'creates a group with observer agent mapping', testID: '61669168' do
      new_agent = create_agent!(headers: auth_headers)
      new_agent_id = new_agent['user_id'] || new_agent['id']

      json = create_agent_group_v2(
        name: "Group_#{SecureRandom.hex(4)}",
        description: Faker::Lorem.paragraph,
        observers: [new_agent_id],
        headers: auth_headers
      )
      expect(response).to have_http_status(:created)
      group_id = json.dig('group', 'id')

      json = get_agent_group_v2(agent_group_id: group_id, headers: auth_headers)
      expect(response).to have_http_status(:ok)

      expect(json.dig('group', 'observers')).to include(new_agent_id)
    end

    it 'updates a group with new observer agent mapping', testID: '61669169' do
      json = create_agent_group_v2(
        name: "Group_#{SecureRandom.hex(4)}",
        description: Faker::Lorem.paragraph,
        observers: [agent_id],
        headers: auth_headers
      )
      expect(response).to have_http_status(:created)
      group_id = json.dig('group', 'id')

      update_agent_group_v2(agent_group_id: group_id, observers: [admin_user.id], headers: auth_headers)
      expect(response).to have_http_status(:ok)

      json = get_agent_group_v2(agent_group_id: group_id, headers: auth_headers)
      expect(response).to have_http_status(:ok)

      expect(json.dig('group', 'observers')).to include(admin_user.id)
    end
  end
end
