# frozen_string_literal: true

RSpec.describe 'API V2 Groups - Secret Group Restricted Attribute', type: :request do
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

  let(:agent_id) do
    agent = create_agent!(headers: cookie_headers)
    agent['id']
  end

  def create_restricted_group_for_test
    create_agent_group_v2(
      name: "Group #{SecureRandom.hex(4)}",
      description: SecureRandom.hex(8),
      members: [agent_id],
      leaders: [agent_id],
      restricted: true,
      auto_ticket_assign: true,
      escalate_to: agent_id,
      unassigned_for: '30m',
      headers: v2_headers
    )
  end

  # ════════════════════════════════════════════════════════════════
  #  CREATE
  # ════════════════════════════════════════════════════════════════

  it 'defaults restricted to false when not specified during create', testID: '61658107' do
    result = create_agent_group_v2(
      name: "Group #{SecureRandom.hex(4)}",
      description: SecureRandom.hex(8),
      members: [agent_id],
      auto_ticket_assign: true,
      escalate_to: agent_id,
      unassigned_for: '30m',
      headers: v2_headers
    )

    expect(response).to have_http_status(:created)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    expect(result.dig('group', 'restricted')).to be(false)
  end

  it 'creates a group with restricted set to true', testID: '61658108' do
    result = create_restricted_group_for_test

    expect(response).to have_http_status(:created)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    expect(result.dig('group', 'restricted')).to be(true)
  end

  # ════════════════════════════════════════════════════════════════
  #  VIEW
  # ════════════════════════════════════════════════════════════════

  it 'returns restricted true when viewing a restricted group', testID: '61658109' do
    result = create_restricted_group_for_test
    expect(response).to have_http_status(:created)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    group_id = result.dig('group', 'id')

    view_result = get_agent_group_v2(agent_group_id: group_id, headers: v2_headers)

    expect(response).to have_http_status(:ok)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    expect(view_result.dig('group', 'restricted')).to be(true)
  end

  it 'returns restricted false when viewing an updated unrestricted group', testID: '61658111' do
    result = create_restricted_group_for_test
    expect(response).to have_http_status(:created)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    group_id = result.dig('group', 'id')

    update_agent_group_v2(agent_group_id: group_id, restricted: false, headers: v2_headers)
    expect(response).to have_http_status(:ok)
    expect(response.content_type).to eq('application/json; charset=utf-8')

    view_result = get_agent_group_v2(agent_group_id: group_id, headers: v2_headers)

    expect(response).to have_http_status(:ok)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    expect(view_result.dig('group', 'restricted')).to be(false)
  end

  # ════════════════════════════════════════════════════════════════
  #  UPDATE
  # ════════════════════════════════════════════════════════════════

  it 'updates restricted from true to false', testID: '61658110' do
    result = create_restricted_group_for_test
    expect(response).to have_http_status(:created)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    group_id = result.dig('group', 'id')

    update_result = update_agent_group_v2(agent_group_id: group_id, restricted: false, headers: v2_headers)

    expect(response).to have_http_status(:ok)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    expect(update_result.dig('group', 'restricted')).to be(false)
  end

  it 'updates restricted from false back to true with leaders', testID: '61658112' do
    result = create_restricted_group_for_test
    expect(response).to have_http_status(:created)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    group_id = result.dig('group', 'id')

    update_agent_group_v2(agent_group_id: group_id, restricted: false, headers: v2_headers)
    expect(response).to have_http_status(:ok)
    expect(response.content_type).to eq('application/json; charset=utf-8')

    update_result = update_agent_group_v2(
      agent_group_id: group_id,
      restricted: true,
      leaders: [agent_id],
      headers: v2_headers
    )

    expect(response).to have_http_status(:ok)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    expect(update_result.dig('group', 'restricted')).to be(true)
  end

  # ════════════════════════════════════════════════════════════════
  #  LIST
  # ════════════════════════════════════════════════════════════════

  it 'includes restricted attribute in all groups listing', testID: '61658113' do
    create_restricted_group_for_test
    expect(response).to have_http_status(:created)
    expect(response.content_type).to eq('application/json; charset=utf-8')

    list_result = list_agent_groups_v2(headers: v2_headers)

    expect(response).to have_http_status(:ok)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    list_result['groups'].each do |group|
      expect(group).to have_key('restricted')
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  DELETE
  # ════════════════════════════════════════════════════════════════

  it 'deletes a restricted group', testID: '61658114' do
    result = create_restricted_group_for_test
    expect(response).to have_http_status(:created)
    expect(response.content_type).to eq('application/json; charset=utf-8')
    group_id = result.dig('group', 'id')

    delete_agent_group_v2(agent_group_id: group_id, headers: v2_headers)

    expect(response).to have_http_status(:no_content)
  end
end
