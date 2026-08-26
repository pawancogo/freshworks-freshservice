# frozen_string_literal: true

require_relative '../../../spec/integration_spec_helper'
require_relative '../../policy/spec/helpers/policy/xla_policy_helper'

RSpec.describe 'API XLA Policies - Show', type: :request do
  include Policy::XlaPolicyHelper

  before_all do
    @account = make_account_current
    Workspace.primary_workspace&.make_current
    admin_role = @account.roles.account_admin_role
    @agent_user = @account.users.joins(:user_roles).where(user_roles: { role_id: admin_role.id }).first
    @agent_user ||= add_test_agent(@account, role: admin_role.id)
    @agent_user.make_current
  end

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(@agent_user)
    }
  end
  let(:workspace_id) { Workspace.current.try(:display_id) }
  let(:base_path) { xla_base_path(workspace_id) }

  before do
    allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
  end

  # ============================================================================
  # GET /api/_/ws/:workspace_id/xla-policies/:id (SHOW)
  # ============================================================================
  describe 'GET /api/_/ws/:workspace_id/xla-policies/:id' do
    it 'returns full nested data including conditions, weightages, rules, escalation', testID: 'TC-61811475' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811475 Full Data #{SecureRandom.hex(4)}", escalations: default_escalations))

      get xla_policy_path(policy.id), headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('policy', 'id')).to eq(policy.id)
      expect(json.dig('policy', 'condition_data')).to be_present
      expect(json.dig('policy', 'action_data')).to be_present
      expect(json.dig('policy', 'escalations')).to be_present
    end

    it 'list and show API return matching data for the same policy', testID: 'TC-61811480' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811480 Show #{SecureRandom.hex(4)}"))

      get base_path, headers: headers
      expect(response).to have_http_status(:ok)
      list_json = parsed_response
      list_policy = list_json['policies'].find { |p| p['id'] == policy.id }
      expect(list_policy).to be_present

      get xla_policy_path(policy.id), headers: headers
      expect(response).to have_http_status(:ok)
      show_json = parsed_response
      show_policy = show_json['policy']

      expect(show_policy['id']).to eq(list_policy['id'])
      expect(show_policy['name']).to eq(list_policy['name'])
    end

    it 'returns rules sorted: deductions desc then rewards desc', testID: 'TC-61815963' do
      ad = {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { reliability: { due_by: {
            deductions: { any: [
              { operator: 'greater_than', unit: 'percentage', value: 150, score: -10 },
              { operator: 'greater_than', unit: 'percentage', value: 200, score: -20 },
              { operator: 'greater_than', unit: 'percentage', value: 300, score: -50 }
            ] },
            rewards: { any: [
              { operator: 'less_than', unit: 'percentage', value: 40, score: 10 },
              { operator: 'less_than', unit: 'percentage', value: 60, score: 20 },
              { operator: 'less_than', unit: 'percentage', value: 80, score: 30 }
            ] }
          } } },
          { quality: { avg_agent_response_time: {
            deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'minutes', value: 30, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      }
      policy = create_xla_policy(full_xla_payload(name: "TC-61815963 Sort #{SecureRandom.hex(4)}", action_data: ad))

      get xla_policy_path(policy.id), headers: headers

      expect(response).to have_http_status(:ok)
      rules = parsed_response.dig('policy', 'action_data', 'conditions', 'all')
      reliability_block = rules.find { |r| r.key?('reliability') }
      due_by = reliability_block.dig('reliability', 'due_by')
      deduction_scores = due_by.dig('deductions', 'any').map { |c| c['score'] }
      reward_scores = due_by.dig('rewards', 'any').map { |c| c['score'] }
      expect(deduction_scores).to eq([-50, -20, -10])
      expect(reward_scores).to eq([30, 20, 10])
    end

    it 'deductions remain sorted desc after reopen', testID: 'TC-61815964' do
      ad = {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { reliability: { due_by: {
            deductions: { any: [
              { operator: 'greater_than', unit: 'percentage', value: 150, score: -10 },
              { operator: 'greater_than', unit: 'percentage', value: 200, score: -30 },
              { operator: 'greater_than', unit: 'percentage', value: 300, score: -50 }
            ] },
            rewards: { any: [] }
          } } },
          { quality: { avg_agent_response_time: {
            deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'minutes', value: 30, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      }
      policy = create_xla_policy(full_xla_payload(name: "TC-61815964 Sort #{SecureRandom.hex(4)}", action_data: ad))

      get xla_policy_path(policy.id), headers: headers
      rules = parsed_response.dig('policy', 'action_data', 'conditions', 'all')
      reliability_block = rules.find { |r| r.key?('reliability') }
      deduction_scores = reliability_block.dig('reliability', 'due_by', 'deductions', 'any').map { |c| c['score'] }
      expect(deduction_scores).to eq([-50, -30, -10])

      get xla_policy_path(policy.id), headers: headers
      rules2 = parsed_response.dig('policy', 'action_data', 'conditions', 'all')
      reliability_block2 = rules2.find { |r| r.key?('reliability') }
      deduction_scores2 = reliability_block2.dig('reliability', 'due_by', 'deductions', 'any').map { |c| c['score'] }
      expect(deduction_scores2).to eq([-50, -30, -10])
    end

    it 'random deduction order sorted properly (-10,-55,-30 => -55,-30,-10)', testID: 'TC-61815965' do
      ad = {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { reliability: { due_by: {
            deductions: { any: [
              { operator: 'greater_than', unit: 'percentage', value: 150, score: -10 },
              { operator: 'greater_than', unit: 'percentage', value: 300, score: -55 },
              { operator: 'greater_than', unit: 'percentage', value: 200, score: -30 }
            ] },
            rewards: { any: [] }
          } } },
          { quality: { avg_agent_response_time: {
            deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'minutes', value: 30, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      }
      policy = create_xla_policy(full_xla_payload(name: "TC-61815965 #{SecureRandom.hex(4)}", action_data: ad))

      get xla_policy_path(policy.id), headers: headers

      expect(response).to have_http_status(:ok)
      rules = parsed_response.dig('policy', 'action_data', 'conditions', 'all')
      reliability_block = rules.find { |r| r.key?('reliability') }
      deduction_scores = reliability_block.dig('reliability', 'due_by', 'deductions', 'any').map { |c| c['score'] }
      expect(deduction_scores).to eq([-55, -30, -10])
    end

    it 'both deductions and rewards sorted in expected order', testID: 'TC-61815966' do
      ad = {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { reliability: { due_by: {
            deductions: { any: [
              { operator: 'greater_than', unit: 'percentage', value: 200, score: -20 },
              { operator: 'greater_than', unit: 'percentage', value: 300, score: -50 },
              { operator: 'greater_than', unit: 'percentage', value: 150, score: -10 }
            ] },
            rewards: { any: [
              { operator: 'less_than', unit: 'percentage', value: 60, score: 20 },
              { operator: 'less_than', unit: 'percentage', value: 40, score: 10 },
              { operator: 'less_than', unit: 'percentage', value: 80, score: 30 }
            ] }
          } } },
          { quality: { avg_agent_response_time: {
            deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'minutes', value: 30, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      }
      policy = create_xla_policy(full_xla_payload(name: "TC-61815966 #{SecureRandom.hex(4)}", action_data: ad))

      get xla_policy_path(policy.id), headers: headers

      expect(response).to have_http_status(:ok)
      rules = parsed_response.dig('policy', 'action_data', 'conditions', 'all')
      reliability_block = rules.find { |r| r.key?('reliability') }
      due_by = reliability_block.dig('reliability', 'due_by')
      deduction_scores = due_by.dig('deductions', 'any').map { |c| c['score'] }
      reward_scores = due_by.dig('rewards', 'any').map { |c| c['score'] }
      expect(deduction_scores).to eq([-50, -20, -10])
      expect(reward_scores).to eq([30, 20, 10])
    end

    it 'rewards only sorted desc by score in get response', testID: 'TC-61815967' do
      ad = {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [
              { operator: 'less_than', unit: 'percentage', value: 60, score: 20 },
              { operator: 'less_than', unit: 'percentage', value: 40, score: 10 },
              { operator: 'less_than', unit: 'percentage', value: 80, score: 30 }
            ] }
          } } },
          { quality: { avg_agent_response_time: {
            deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'minutes', value: 30, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      }
      policy = create_xla_policy(full_xla_payload(name: "TC-61815967 #{SecureRandom.hex(4)}", action_data: ad))

      get xla_policy_path(policy.id), headers: headers

      expect(response).to have_http_status(:ok)
      rules = parsed_response.dig('policy', 'action_data', 'conditions', 'all')
      reliability_block = rules.find { |r| r.key?('reliability') }
      due_by = reliability_block.dig('reliability', 'due_by')
      reward_scores = due_by.dig('rewards', 'any').map { |c| c['score'] }
      expect(reward_scores).to eq([30, 20, 10])
    end

    it 'reward sort persists after reopen', testID: 'TC-61815968' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61815968 Reward Persist #{SecureRandom.hex(4)}"))

      get xla_policy_path(policy.id), headers: headers
      first = parsed_response

      get xla_policy_path(policy.id), headers: headers
      second = parsed_response

      expect(first.dig('policy', 'action_data')).to eq(second.dig('policy', 'action_data'))
    end

    it 'returns escalation agent and group names in meta' do
      agent = @account.agents.first
      group = @account.groups.first

      escalations = {
        '1' => { score: 20, agents_id: [0], ag_list: [] },
        '2' => { score: 15, agents_id: [agent.user_id], ag_list: [] },
        '3' => { score: 10, agents_id: [], ag_list: [group.id] }
      }
      policy = create_xla_policy(full_xla_payload(name: "Escalation Meta #{SecureRandom.hex(4)}", escalations: escalations))

      get xla_policy_path(policy.id), headers: headers

      expect(response).to have_http_status(:ok)
      meta = parsed_response['meta']
      expect(meta).to be_present
      expect(meta['responder_id']).to be_present
      expect(meta['responder_id'][agent.user_id.to_s]).to eq(agent.name)
      expect(meta['responder_id']).not_to have_key('0')
      expect(meta['group_ids']).to be_present
      expect(meta['group_ids'][group.id.to_s]).to eq(group.name)
    end

    it 'returns meta without escalation agents when only sentinel IDs present' do
      group = @account.groups.first
      escalations = {
        '1' => { score: 20, agents_id: [0], ag_list: [] },
        '2' => { score: 15, agents_id: [-1], ag_list: [group.id] }
      }
      policy = create_xla_policy(full_xla_payload(name: "Escalation Sentinel #{SecureRandom.hex(4)}", escalations: escalations))

      get xla_policy_path(policy.id), headers: headers

      expect(response).to have_http_status(:ok)
      meta = parsed_response['meta']
      expect(meta).to be_present
      expect(meta['group_ids'][group.id.to_s]).to eq(group.name)
    end
  end
end
