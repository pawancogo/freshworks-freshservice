# frozen_string_literal: true

RSpec.describe 'API V2 Groups - Secret Group Leaders', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper

  let(:admin_user) { @account.account_managers.first }
  let(:headers) { {} }
  let(:v2_headers) { headers.merge('Authorization' => generate_authorization_header(admin_user)) }
  let(:cookie_headers) { headers.merge('HTTP_COOKIE' => generate_cookie(admin_user)) }

  before do
    @account.make_current
    Account.current.define_singleton_method(:msp_enabled?) { true }
    enable_feature(:secret_groups)
    Account.current.reset_feature_from_cache_variable
  end

  def create_test_agents(count = 2)
    Array.new(count) do
      agent = create_agent!(headers: cookie_headers)
      agent['id']
    end
  end

  def create_restricted_group(role: :members, agent_ids:, leader_ids: nil, **extra)
    create_agent_group_v2(
      name: "Group #{SecureRandom.hex(4)}",
      description: SecureRandom.hex(8),
      restricted: true,
      leaders: leader_ids || agent_ids,
      headers: v2_headers,
      **{ role => agent_ids },
      **extra
    )
  end

  # ════════════════════════════════════════════════════════════════
  #  RESTRICTED GROUP CREATE
  # ════════════════════════════════════════════════════════════════

  it 'creates restricted group with valid leader who is member or observer', testID: '61658083' do
    agent_ids = create_test_agents(2)

    aggregate_failures do
      %w[members observers].each do |role|
        result = create_agent_group_v2(
          name: "Group #{SecureRandom.hex(4)}",
          restricted: true,
          leaders: agent_ids,
          headers: v2_headers,
          **{ role.to_sym => agent_ids }
        )

        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        group = result['group']
        expect(group['leaders']).to match_array(agent_ids)
        expect(group[role]).to match_array(agent_ids)
        expect(group['restricted']).to be true
      end
    end
  end

  it 'requires leaders only when creating restricted group', testID: '61658084' do
    agent_ids = create_test_agents(1)

    aggregate_failures do
      create_agent_group_v2(
        name: "Group #{SecureRandom.hex(4)}",
        members: agent_ids,
        restricted: true,
        headers: v2_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = parsed_response
      expect(json['errors'].first['message']).to include('restricted group needs to be assigned a group leader')

      create_agent_group_v2(
        name: "Group #{SecureRandom.hex(4)}",
        members: agent_ids,
        restricted: false,
        headers: v2_headers
      )
      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')
    end
  end

  it 'validates leaders must be from members or observers list on create', testID: '61658087' do
    agent_ids = create_test_agents(2)

    aggregate_failures do
      %w[members observers].each do |role|
        result = create_agent_group_v2(
          name: "Group #{SecureRandom.hex(4)}",
          restricted: true,
          leaders: [agent_ids[1]],
          headers: v2_headers,
          **{ role.to_sym => [agent_ids[0]] }
        )

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(result['errors'].first['message']).to include('group leader should be either a member or an observer')
      end
    end
  end

  it 'rejects leaders on non-restricted group', testID: '61658091' do
    agent_ids = create_test_agents(2)

    result = create_agent_group_v2(
      name: "Group #{SecureRandom.hex(4)}",
      members: agent_ids,
      restricted: false,
      leaders: agent_ids,
      headers: v2_headers
    )

    expect(response).to have_http_status(:bad_request)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    expect(result['errors'].first['message']).to include('unrestricted group cannot have a group leader')
  end

  # ════════════════════════════════════════════════════════════════
  #  RESTRICTED GROUP UPDATE
  # ════════════════════════════════════════════════════════════════

  it 'prevents updating leaders on non-restricted group', testID: '61658085' do
    agent_ids = create_test_agents(2)

    result = create_restricted_group(agent_ids: agent_ids)
    expect(response).to have_http_status(:created)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    group_id = result.dig('group', 'id')

    update_agent_group_v2(agent_group_id: group_id, restricted: false, headers: v2_headers)
    expect(response).to have_http_status(:ok)
    expect(response.content_type).to eq('application/json; charset=utf-8')

    result = update_agent_group_v2(agent_group_id: group_id, leaders: [agent_ids[0]], headers: v2_headers)
    expect(response).to have_http_status(:bad_request)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    expect(result['errors'].first['message']).to include('unrestricted group cannot have a group leader')

    result = get_agent_group_v2(agent_group_id: group_id, headers: v2_headers)
    expect(response).to have_http_status(:ok)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    expect(result.dig('group', 'leaders')).to be_blank
  end

  it 'requires at least one leader when updating restricted group', testID: '61658086' do
    agent_ids = create_test_agents(2)

    result = create_restricted_group(agent_ids: agent_ids)
    expect(response).to have_http_status(:created)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    group_id = result.dig('group', 'id')

    aggregate_failures do
      result = update_agent_group_v2(agent_group_id: group_id, leaders: [agent_ids[0]], headers: v2_headers)
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(result.dig('group', 'leaders')).to eq([agent_ids[0]])

      result = update_agent_group_v2(agent_group_id: group_id, leaders: [], headers: v2_headers)
      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(result['errors'].first['message']).to include('restricted group needs to be assigned a group leader')
    end
  end

  it 'validates leaders must be from group agents on update', testID: '61658088' do
    agent_ids = create_test_agents(2)

    aggregate_failures do
      %w[members observers].each do |role|
        result = create_agent_group_v2(
          name: "Group #{SecureRandom.hex(4)}",
          restricted: true,
          leaders: [agent_ids[0]],
          headers: v2_headers,
          **{ role.to_sym => [agent_ids[0]] }
        )
        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        group_id = result.dig('group', 'id')

        result = update_agent_group_v2(agent_group_id: group_id, leaders: [agent_ids[1]], headers: v2_headers)
        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq('application/json; charset=utf-8')
        expect(result['errors'].first['message']).to include('group leader should be either a member or an observer')
      end
    end
  end

  it 'prevents removing sole leader via member removal and agent operations', testID: '61658089' do
    agent_ids = create_test_agents(2)

    %w[members observers].each do |role|
      result = create_agent_group_v2(
        name: "Group #{SecureRandom.hex(4)}",
        restricted: true,
        leaders: agent_ids,
        headers: v2_headers,
        **{ role.to_sym => agent_ids }
      )
      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      group_id = result.dig('group', 'id')

      update_agent_group_v2(agent_group_id: group_id, headers: v2_headers, **{ role.to_sym => [agent_ids[0]] })
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      result = update_agent_group_v2(agent_group_id: group_id, headers: v2_headers, **{ role.to_sym => [] })
      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(result['errors'].first['message']).to include('cannot remove the only group leader')
    end

    create_restricted_group(agent_ids: [agent_ids[0]], leader_ids: [agent_ids[0]])
    expect(response).to have_http_status(:created)
    expect(response.content_type).to eq('application/json; charset=utf-8')

    aggregate_failures 'agent operations on sole group leader' do
      delete_agent(user_id: agent_ids[0], headers: v2_headers)
      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(parsed_response['errors'].first['message']).to include('cannot be deactivated')

      convert_agent_to_requester(user_id: agent_ids[0], headers: v2_headers)
      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(parsed_response['errors'].first['message']).to include('cannot be converted')

      forget_agent(user_id: agent_ids[0], headers: v2_headers)
      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(parsed_response['errors'].first['message']).to include('cannot be forgotten')
    end
  end

  it 'preserves members list when updating leaders in restricted group', testID: '61658090' do
    agent_ids = create_test_agents(2)

    %w[members observers].each do |role|
      cross_role = (role == 'members') ? 'observers' : 'members'

      result = create_agent_group_v2(
        name: "Group #{SecureRandom.hex(4)}",
        restricted: true,
        leaders: [agent_ids[0]],
        headers: v2_headers,
        **{ role.to_sym => [agent_ids[0]] }
      )
      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      group_id = result.dig('group', 'id')

      result = update_agent_group_v2(
        agent_group_id: group_id,
        leaders: [agent_ids[0]],
        headers: v2_headers,
        **{ cross_role.to_sym => [agent_ids[1]] }
      )
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(result.dig('group', 'leaders')).to eq([agent_ids[0]])

      result = update_agent_group_v2(
        agent_group_id: group_id,
        leaders: [agent_ids[1]],
        headers: v2_headers,
        **{ role.to_sym => [agent_ids[1]] }
      )
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(result.dig('group', 'leaders')).to eq([agent_ids[1]])

      update_agent_group_v2(
        agent_group_id: group_id,
        leaders: agent_ids,
        headers: v2_headers,
        **{ role.to_sym => agent_ids }
      )
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      result = update_agent_group_v2(agent_group_id: group_id, leaders: [agent_ids[0]], headers: v2_headers)
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(result.dig('group', role)).to match_array(agent_ids)

      result = update_agent_group_v2(agent_group_id: group_id, leaders: [], headers: v2_headers)
      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(result['errors'].first['message']).to include('restricted group needs to be assigned a group leader')

      result = update_agent_group_v2(agent_group_id: group_id, headers: v2_headers, **{ role.to_sym => [] })
      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(result['errors'].first['message']).to include('cannot remove the only group leader')

      result = get_agent_group_v2(agent_group_id: group_id, headers: v2_headers)
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(result.dig('group', 'leaders')).to include(agent_ids[0])
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  RESTRICTED GROUP DELETE
  # ════════════════════════════════════════════════════════════════

  it 'deletes a restricted group', testID: '61658092' do
    agent_ids = create_test_agents(2)

    result = create_restricted_group(agent_ids: agent_ids)
    expect(response).to have_http_status(:created)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    group_id = result.dig('group', 'id')

    delete_agent_group_v2(agent_group_id: group_id, headers: v2_headers)
    expect(response).to have_http_status(:no_content)
  end
end
