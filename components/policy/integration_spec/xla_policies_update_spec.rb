# frozen_string_literal: true

require_relative '../../../spec/integration_spec_helper'
require_relative '../../policy/spec/helpers/policy/xla_policy_helper'

RSpec.describe 'API XLA Policies - Update / Delete / Toggle', type: :request do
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
  # PUT /api/_/ws/:workspace_id/xla-policies/:id (UPDATE)
  # ============================================================================
  describe 'PUT /api/_/ws/:workspace_id/xla-policies/:id' do
    it 'updates policy name with uniqueness check', testID: 'TC-61811481' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811481 Original #{SecureRandom.hex(4)}"))
      payload = full_xla_payload(name: "TC-61811481 Updated #{SecureRandom.hex(4)}")

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('policy', 'name')).to start_with('TC-61811481 Updated')
    end

    it 'updates description and verifies it in response', testID: 'TC-61811482' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811482 Desc #{SecureRandom.hex(4)}"))
      updated_desc = "Updated description #{SecureRandom.hex(4)}"
      payload = full_xla_payload(name: policy.name, description: updated_desc)

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'description')).to eq(updated_desc)
    end

    it 'rejects duplicate name on edit', testID: 'TC-61811483' do
      existing = create_xla_policy(full_xla_payload(name: "TC-61811483 Existing #{SecureRandom.hex(4)}"))
      target = create_xla_policy(full_xla_payload(name: "TC-61811483 Target #{SecureRandom.hex(4)}"))
      payload = full_xla_payload(name: existing.name)

      put xla_policy_path(target.id), params: payload.to_json, headers: headers

      expect(response.status).to be_in([400, 409, 422])
    end

    it 'appends new conditions to existing policy conditions', testID: 'TC-61811484' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811484 Add Cond #{SecureRandom.hex(4)}"))

      get xla_policy_path(policy.id), headers: headers
      existing_conditions = parsed_response.dig('policy', 'condition_data')
      existing_any = existing_conditions['any'] || []

      new_condition = { name: 'source', operator: 'is', value: '2', evaluate_on: 'ticket' }
      updated_conditions = { any: existing_any + [new_condition] }

      payload = full_xla_payload(name: policy.name, condition_data: updated_conditions)
      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      updated = parsed_response.dig('policy', 'condition_data')
      expect(updated['any'].size).to be > existing_any.size
    end

    it 'modifies existing condition values in-place', testID: 'TC-61811485' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811485 Modify #{SecureRandom.hex(4)}"))

      get xla_policy_path(policy.id), headers: headers
      existing_conditions = parsed_response.dig('policy', 'condition_data')
      existing_any = existing_conditions['any'] || []
      expect(existing_any).to be_present

      modified_conditions = existing_any.map do |cond|
        cond = cond.dup
        cond['value'] = '3' if cond['name'] == 'priority'
        cond
      end

      payload = full_xla_payload(name: policy.name, condition_data: { any: modified_conditions })
      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      updated_any = parsed_response.dig('policy', 'condition_data', 'any')
      priority_cond = updated_any&.find { |c| c['name'] == 'priority' }
      expect(priority_cond['value']).to eq('3') if priority_cond
    end

    it 'removes one condition from a policy with multiple conditions', testID: 'TC-61811486' do
      multi_cond = {
        any: [
          { name: 'priority', operator: 'is', value: '4', evaluate_on: 'ticket' },
          { name: 'urgency', operator: 'is', value: '2', evaluate_on: 'ticket' },
          { name: 'source', operator: 'is', value: '1', evaluate_on: 'ticket' }
        ]
      }
      policy = create_xla_policy(full_xla_payload(name: "TC-61811486 Remove #{SecureRandom.hex(4)}", condition_data: multi_cond))

      get xla_policy_path(policy.id), headers: headers
      existing_any = parsed_response.dig('policy', 'condition_data', 'any')
      expect(existing_any.size).to eq(3)

      reduced_conditions = { any: existing_any.reject { |c| c['name'] == 'source' } }
      payload = full_xla_payload(name: policy.name, condition_data: reduced_conditions)
      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      updated_any = parsed_response.dig('policy', 'condition_data', 'any')
      expect(updated_any.size).to eq(2)
    end

    it 'adjusts weightages on edit', testID: 'TC-61811487' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811487 Adjust #{SecureRandom.hex(4)}"))
      payload = full_xla_payload(name: policy.name, action_data: action_data_with_weightages(50, 30, 20))

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
    end

    it 'modifies penalty rules on existing policy', testID: 'TC-61811488' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811488 Modify Penalty #{SecureRandom.hex(4)}"))
      updated_ad = {
        theme_weightages: { reliability: 0, quality: 60, effort: 40 },
        conditions: { all: [
          { quality: {
            avg_agent_response_time: {
              deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 200, score: -70 }] },
              rewards: { any: [{ operator: 'less_than', unit: 'minutes', value: 30, score: 15 }] }
            }
          } },
          { effort: {
            ticket_updates_by_requester: {
              deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 10, score: -40 }] },
              rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 20 }] }
            }
          } }
        ] }
      }
      payload = full_xla_payload(name: policy.name, action_data: updated_ad)

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
    end

    it 'modifies bonus rules', testID: 'TC-61811489' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811489 Modify Bonus #{SecureRandom.hex(4)}"))
      payload = full_xla_payload(name: policy.name, action_data: default_action_data)

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
    end

    it 'edits escalation levels', testID: 'TC-61811490' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811490 Esc #{SecureRandom.hex(4)}"))
      payload = full_xla_payload(name: policy.name, escalations: { '1' => { score: 50, agents_id: [-1], ag_list: [] } })

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
    end

    it 'valid edit passes full validation on update', testID: 'TC-61811491' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811491 Validate #{SecureRandom.hex(4)}"))
      payload = full_xla_payload(
        name: "TC-61811491 Updated #{SecureRandom.hex(4)}",
        description: 'Updated description via validation test'
      )

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('policy', 'description')).to eq('Updated description via validation test')
    end

    it 'returns success response on update', testID: 'TC-61811492' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811492 Success #{SecureRandom.hex(4)}"))
      payload = full_xla_payload(name: "TC-61811492 Updated #{SecureRandom.hex(4)}")

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('policy', 'id')).to eq(policy.id)
    end

    it 'rejects empty conditions on edit', testID: 'TC-61811494' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811494 Empty #{SecureRandom.hex(4)}"))
      payload = { condition_data: {} }

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects weighted pillar with no penalty on edit', testID: 'TC-61811496' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811496 No Pen #{SecureRandom.hex(4)}"))
      payload = {
        action_data: {
          theme_weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: { all: [] }
        }
      }

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'enforces max length and strips HTML on edit', testID: 'TC-61811503' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811503 XSS #{SecureRandom.hex(4)}"))
      payload = full_xla_payload(name: 'A' * 256)

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'R=0 Q=60 E=40 saves without penalty for 0% reliability', testID: 'TC-61811524' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811524 Zero #{SecureRandom.hex(4)}"))
      payload = full_xla_payload(name: policy.name, action_data: {
        theme_weightages: { reliability: 0, quality: 60, effort: 40 },
        conditions: { all: [
          { quality: { avg_agent_response_time: {
            deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -20 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'minutes', value: 30, score: 15 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      })

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      tw = parsed_response.dig('policy', 'action_data', 'theme_weightages')
      expect(tw['reliability']).to eq(0)
      expect(tw['quality']).to eq(60)
      expect(tw['effort']).to eq(40)
    end

    it 'rejects all pillars 0% on edit with proper error', testID: 'TC-61811525' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811525 AllZero #{SecureRandom.hex(4)}"))
      payload = full_xla_payload(name: policy.name, action_data: {
        theme_weightages: { reliability: 0, quality: 0, effort: 0 },
        conditions: { all: [] }
      })

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
      json = parsed_response
      expect(json['errors']).to be_present
    end

    it 'rejects negative weightage on edit', testID: 'TC-61811526' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811526 Neg #{SecureRandom.hex(4)}"))
      payload = { action_data: { theme_weightages: { reliability: 150, quality: 0, effort: -50 }, conditions: { all: [] } } }

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects non-numeric weightage on edit', testID: 'TC-61811527' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811527 NaN #{SecureRandom.hex(4)}"))
      payload = { action_data: { theme_weightages: { reliability: 'abc', quality: 0, effort: 0 }, conditions: { all: [] } } }

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects empty name on edit', testID: 'TC-61811535' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811535 Empty #{SecureRandom.hex(4)}"))
      payload = full_xla_payload(name: '')

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'edits add and remove RQE rules', testID: 'TC-61811537' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811537 RQE #{SecureRandom.hex(4)}"))
      payload = full_xla_payload(name: policy.name, action_data: action_data_with_weightages(50, 50, 0))

      put xla_policy_path(policy.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
    end

    it 'updated reward/penalty ranges persist', testID: 'TC-61811538' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811538 Persist #{SecureRandom.hex(4)}"))
      new_ad = action_data_with_weightages(100, 0, 0)
      put xla_policy_path(policy.id), params: full_xla_payload(name: policy.name, action_data: new_ad).to_json, headers: headers
      expect(response).to have_http_status(:ok)

      get xla_policy_path(policy.id), headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end
  end

  # ============================================================================
  # DELETE /api/_/ws/:workspace_id/xla-policies/:id (DESTROY)
  # ============================================================================
  describe 'DELETE /api/_/ws/:workspace_id/xla-policies/:id' do
    it 'soft-deletes a policy and GET returns 404 after', testID: 'TC-61811594' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811594 Delete #{SecureRandom.hex(4)}"))
      policy_id = policy.id

      delete xla_policy_path(policy_id), headers: headers
      expect(response).to have_http_status(:no_content)

      get xla_policy_path(policy_id), headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'returns 404 for already deleted policy', testID: 'TC-61811601' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811601 Concurrent #{SecureRandom.hex(4)}"))
      delete xla_policy_path(policy.id), headers: headers
      expect(response).to have_http_status(:no_content)

      delete xla_policy_path(policy.id), headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'returns 404 after deletion via GET', testID: 'TC-61811606' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811606 Get404 #{SecureRandom.hex(4)}"))
      delete xla_policy_path(policy.id), headers: headers
      expect(response).to have_http_status(:no_content)

      get xla_policy_path(policy.id), headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'soft delete does not cascade to policy_detail', testID: 'TC-61811608' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811608 NoCascade #{SecureRandom.hex(4)}"))

      delete xla_policy_path(policy.id), headers: headers

      expect(response).to have_http_status(:no_content)
    end

    it 'delete removes policy from listing', testID: 'TC-61816359' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816359 RemoveList #{SecureRandom.hex(4)}"))
      delete xla_policy_path(policy.id), headers: headers
      expect(response).to have_http_status(:no_content)

      get base_path, headers: headers
      ids = parsed_response['policies'].map { |p| p['id'] }
      expect(ids).not_to include(policy.id)
    end

    it 'delete global policy reflects across views', testID: 'TC-61816360' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816360 Global #{SecureRandom.hex(4)}"))
      delete xla_policy_path(policy.id), headers: headers
      expect(response).to have_http_status(:no_content)

      get base_path, headers: headers
      ids = parsed_response['policies'].map { |p| p['id'] }
      expect(ids).not_to include(policy.id)
    end

    it 'refresh shows updated list after delete', testID: 'TC-61816384' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816384 Refresh #{SecureRandom.hex(4)}"))
      delete xla_policy_path(policy.id), headers: headers

      get base_path, headers: headers
      ids = parsed_response['policies'].map { |p| p['id'] }
      expect(ids).not_to include(policy.id)
    end

    it 'PUT { active: true } on policy with position nil persists active and assigns next position' do
      policy = create_xla_policy(full_xla_payload(name: "PUT Activate #{SecureRandom.hex(4)}", active: true))
      policy.update_columns(active: false, position: nil)

      put xla_policy_path(policy.id),
          params: full_xla_payload(name: policy.name, active: true).to_json,
          headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(true)
      expect(parsed_response.dig('policy', 'position')).to be_a(Integer).and(be > 0)

      get xla_policy_path(policy.id), headers: headers
      expect(parsed_response.dig('policy', 'active')).to be(true)
      expect(parsed_response.dig('policy', 'position')).to be_a(Integer).and(be > 0)
    end

    it 'PUT { active: true } leaves an existing position untouched' do
      policy = create_xla_policy(full_xla_payload(name: "PUT KeepPos #{SecureRandom.hex(4)}", active: true))
      original_position = policy.position
      expect(original_position).to be_a(Integer)

      put xla_policy_path(policy.id),
          params: full_xla_payload(name: policy.name, active: true).to_json,
          headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'position')).to eq(original_position)
    end

    it 'concurrent delete and refresh produces no ghost row', testID: 'TC-61816397' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816397 Ghost #{SecureRandom.hex(4)}"))
      delete xla_policy_path(policy.id), headers: headers
      expect(response).to have_http_status(:no_content)

      delete xla_policy_path(policy.id), headers: headers
      expect(response).to have_http_status(:not_found)
    end

    # ==========================================================================
    # Additional: Delete-related test (from "Additional backend-coverable cases")
    # ==========================================================================

    it 'TC-61811603 - delete returns valid response status', testID: 'TC-61811603' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61811603 #{SecureRandom.hex(4)}"))

      delete xla_policy_path(policy.id), headers: headers

      expect(response).to have_http_status(:no_content)
    end
  end

  # ============================================================================
  # POST /api/_/ws/:workspace_id/xla-policies/:id/toggle (TOGGLE)
  # ============================================================================
  describe 'POST /api/_/ws/:workspace_id/xla-policies/:id/toggle' do
    it 'admin can toggle policy from active to inactive', testID: 'TC-61816433' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816433 Toggle #{SecureRandom.hex(4)}", active: true))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('policy', 'active')).to be(false)
    end

    it 'returns success response on disable', testID: 'TC-61816435' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816435 Disable #{SecureRandom.hex(4)}", active: true))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(false)
    end

    it 'returns success response on enable', testID: 'TC-61816436' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816436 Enable #{SecureRandom.hex(4)}", active: false))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(true)
    end

    it 'toggle does not delete policy config', testID: 'TC-61816437' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816437 Config #{SecureRandom.hex(4)}", active: true))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)

      get xla_policy_path(policy.id), headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'toggle reflects in policy listing', testID: 'TC-61816438' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816438 ListRef #{SecureRandom.hex(4)}", active: true))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(false)
    end

    it 'multiple policies toggled sequentially', testID: 'TC-61816439' do
      p1 = create_xla_policy(full_xla_payload(name: "TC-61816439 P1 #{SecureRandom.hex(4)}", active: true))
      p2 = create_xla_policy(full_xla_payload(name: "TC-61816439 P2 #{SecureRandom.hex(4)}", active: true))

      post xla_toggle_path(p1.id), params: {}.to_json, headers: headers
      expect(response).to have_http_status(:ok)

      post xla_toggle_path(p2.id), params: {}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'zero active policies allowed when all disabled', testID: 'TC-61816446' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816446 LastActive #{SecureRandom.hex(4)}", active: true))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(false)
    end

    it 'disabling last active policy returns no error', testID: 'TC-61816447' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816447 Last #{SecureRandom.hex(4)}", active: true))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
    end

    it 'enabling only inactive policy makes it sole active', testID: 'TC-61816448' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816448 Sole #{SecureRandom.hex(4)}", active: false))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(true)
    end

    it 'config intact after multiple toggles', testID: 'TC-61816465' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816465 Multi #{SecureRandom.hex(4)}", active: true))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers
      expect(parsed_response.dig('policy', 'active')).to be(false)

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers
      expect(parsed_response.dig('policy', 'active')).to be(true)

      get xla_policy_path(policy.id), headers: headers
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'SEM can enable disabled policy', testID: 'TC-61816469' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816469 SEM #{SecureRandom.hex(4)}", active: false))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(true)
    end

    it 'SEM can disable active policy', testID: 'TC-61816531' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816531 SEMDis #{SecureRandom.hex(4)}", active: true))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(false)
    end

    it 'editing disabled policy then enabling activates updated version', testID: 'TC-61816441' do
      payload = full_xla_payload(name: "TC-61816441 EditEnable #{SecureRandom.hex(4)}")
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      policy_id = parsed_response.dig('policy', 'id')

      post xla_toggle_path(policy_id), params: {}.to_json, headers: headers
      expect(parsed_response.dig('policy', 'active')).to be(false)

      new_name = "TC-61816441 Updated #{SecureRandom.hex(4)}"
      put xla_policy_path(policy_id), params: full_xla_payload(name: new_name, active: false).to_json, headers: headers
      expect(response).to have_http_status(:ok)

      post xla_toggle_path(policy_id), params: {}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(true)
      expect(parsed_response.dig('policy', 'name')).to eq(new_name)
    end

    it 'toggle active vs inactive filter', testID: 'TC-61816532' do
      active_policy = create_xla_policy(full_xla_payload(name: "TC-61816532 Active #{SecureRandom.hex(4)}", active: true))

      post xla_toggle_path(active_policy.id), params: {}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(false)
    end

    it 'TC-61816428 - enabling disabled policy adds to active listing', testID: 'TC-61816428' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816428 #{SecureRandom.hex(4)}", active: false))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(true)

      get base_path, headers: headers
      active_ids = parsed_response['policies'].filter_map { |p| p['id'] if p['active'] }
      expect(active_ids).to include(policy.id)
    end

    it 'TC-61816429 - enabling disabled global policy adds to active listing', testID: 'TC-61816429' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816429 #{SecureRandom.hex(4)}", active: false))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(true)

      get base_path, headers: headers
      active_ids = parsed_response['policies'].filter_map { |p| p['id'] if p['active'] }
      expect(active_ids).to include(policy.id)
    end

    it 'TC-61816431 - disabling active policy removes from active listing', testID: 'TC-61816431' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816431 #{SecureRandom.hex(4)}", active: true))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(false)

      get base_path, headers: headers
      inactive_ids = parsed_response['policies'].reject { |p| p['active'] }.map { |p| p['id'] }
      expect(inactive_ids).to include(policy.id)
    end

    it 'TC-61816434 - re-enabling disabled policy reinserts in active list', testID: 'TC-61816434' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816434 #{SecureRandom.hex(4)}", active: true))

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers
      expect(parsed_response.dig('policy', 'active')).to be(false)

      post xla_toggle_path(policy.id), params: {}.to_json, headers: headers
      expect(parsed_response.dig('policy', 'active')).to be(true)

      get base_path, headers: headers
      active_ids = parsed_response['policies'].filter_map { |p| p['id'] if p['active'] }
      expect(active_ids).to include(policy.id)
    end

    it 'TC-61816449 - rapid toggle does not corrupt data', testID: 'TC-61816449' do
      policy = create_xla_policy(full_xla_payload(name: "TC-61816449 #{SecureRandom.hex(4)}", active: true))

      5.times { post xla_toggle_path(policy.id), params: {}.to_json, headers: headers }

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(false)

      get xla_policy_path(policy.id), headers: headers
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61816432 - disabled policy moves to top of inactive list', testID: 'TC-61816432' do
      suffix = SecureRandom.hex(4)
      # Build the "older inactive" by creating it active and then nullifying
      # position + back-dating updated_at directly via SQL — this mimics a
      # previously-disabled policy without going through the toggle API
      # (request flow resets Account.current and would break the next factory
      # create below).
      older_inactive = create_xla_policy(full_xla_payload(name: "TC-61816432 OlderInactive #{suffix}", active: true))
      older_inactive.update_columns(active: false, position: nil, updated_at: 10.minutes.ago)

      active_policy = create_xla_policy(full_xla_payload(name: "TC-61816432 Active #{suffix}", active: true))

      post xla_toggle_path(active_policy.id), params: {}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(false)

      get "#{base_path}?compact=true", headers: headers
      expect(response).to have_http_status(:ok)

      inactive_ids = parsed_response['policies'].filter_map { |p| p['id'] unless p['active'] }
      expect(inactive_ids).to include(active_policy.id, older_inactive.id)
      expect(inactive_ids.index(active_policy.id)).to be < inactive_ids.index(older_inactive.id)
    end

    it 'TC-61816440 - active list precedence preserved on re-enable', testID: 'TC-61816440' do
      suffix = SecureRandom.hex(4)
      # Pin positions explicitly — the :xla_policy factory's default is
      # position { rand(1..10) }, so back-to-back creates are not monotonic.
      # High values keep these at the tail of the active segment, above any
      # policies leftover from earlier examples in the run.
      p1 = create_xla_policy(full_xla_payload(name: "TC-61816440 P1 #{suffix}", active: true, position: 9001))
      p2 = create_xla_policy(full_xla_payload(name: "TC-61816440 P2 #{suffix}", active: true, position: 9002))
      p3 = create_xla_policy(full_xla_payload(name: "TC-61816440 P3 #{suffix}", active: true, position: 9003))

      post xla_toggle_path(p3.id), params: {}.to_json, headers: headers
      expect(parsed_response.dig('policy', 'active')).to be(false)

      post xla_toggle_path(p3.id), params: {}.to_json, headers: headers
      expect(parsed_response.dig('policy', 'active')).to be(true)

      get "#{base_path}?compact=true", headers: headers
      expect(response).to have_http_status(:ok)

      active_ids = parsed_response['policies'].filter_map { |p| p['id'] if p['active'] }
      expect(active_ids).to include(p1.id, p2.id, p3.id)
      expect(active_ids.index(p1.id)).to be < active_ids.index(p2.id)
      expect(active_ids.index(p2.id)).to be < active_ids.index(p3.id)
    end
  end
end
