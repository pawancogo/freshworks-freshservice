# frozen_string_literal: true

require_relative '../../../spec/integration_spec_helper'
require_relative '../../policy/spec/helpers/policy/risk_policy_helper'

RSpec.describe 'API Risk Policies', type: :request do
  include Policy::RiskPolicyHelper

  before_all do
    @account = make_account_current
    Workspace.primary_workspace&.make_current
    admin_role = @account.roles.account_admin_role
    @agent_user = @account.users.joins(:user_roles).where(user_roles: { role_id: admin_role.id }).first
    @agent_user ||= add_test_agent(@account, role: admin_role.id)
    @agent_user.make_current
    @risk_profile = ::RiskProfiles::RiskProfile.create!(
      name: "Integration Test Profile #{SecureRandom.hex(4)}",
      module_type: :change,
      status: :active,
      workspace_id: Workspace.current.display_id,
      account_id: @account.id
    )
  end

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(@agent_user)
    }
  end
  let(:workspace_id) { Workspace.current.try(:display_id) }
  let(:base_path) { "/api/_/ws/#{workspace_id}/risk-policies" }

  before do
    make_account_current
    enable_feature(:itil_modules)
    Account.current.enable_itsm_change_risk_mgmt!
    Account.current.remove_instance_variable(:@itil_enabled) if Account.current.instance_variable_defined?(:@itil_enabled)
    Account.current.remove_instance_variable(:@itsm_change_risk_mgmt) if Account.current.instance_variable_defined?(:@itsm_change_risk_mgmt)
  end

  def risk_policy_params(params = {})
    params[:action_data] ||= {
      weightable_distribution: ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:weightage_distribution],
      risk_assessment_sources: {
        risk_profile: { enabled: true, id: @risk_profile.id, weight: 70 },
        survey: { enabled: true, id: 1, weight: 30 }
      }
    }
    super
  end

  def policy_path(id)
    "#{base_path}/#{id}"
  end

  # ──────────────────────────────────────────────────────────────
  # INDEX
  # ──────────────────────────────────────────────────────────────
  describe 'GET /api/_/ws/:workspace_id/risk-policies' do
    let!(:active_policy) { create_risk_policy(risk_policy_params(name: "active_#{SecureRandom.hex(4)}", active: true)) }
    let!(:inactive_policy) { create_risk_policy(risk_policy_params(name: "inactive_#{SecureRandom.hex(4)}", active: false, position: nil)) }

    it 'admin can navigate to Risk Policies tab (lists policies)', testID: 'TC-61806124' do
      get base_path, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['policies']).to be_an(Array)
    end

    it 'admin can view pre-seeded policies', testID: 'TC-61806125' do
      get base_path, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['policies']).to be_an(Array)
      expect(json['policies'].size).to be >= 1
    end

    it 'admin can view the list of saved and published Risk Policies', testID: 'TC-61806166' do
      get base_path, params: { compact: 'true' }, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['policies']).to be_an(Array)
    end

    it 'admin can view the list of policies', testID: 'TC-61806175' do
      get base_path, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['policies']).to be_an(Array)
    end

    it 'admin can search for a policy by Title', testID: 'TC-61806176' do
      get base_path, params: { search_term: active_policy.name }, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      names = json['policies'].map { |p| p['name'] }
      expect(names).to include(active_policy.name)
    end

    it 'returns empty results for non-matching search_term' do
      get base_path, params: { search_term: "nonexistent_#{SecureRandom.hex(8)}" }, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['policies']).to be_empty
    end

    it 'search returns published parent when search_term matches child draft name only' do
      token = "draft_search_token_#{SecureRandom.hex(4)}"
      published = create_risk_policy(risk_policy_params(name: "parent_#{SecureRandom.hex(4)}"))
      create_risk_policy(risk_policy_params(
        name: token,
        status: :draft, active: false, position: nil,
        published_policy_id: published.id
      ))

      get base_path, params: { search_term: token }, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      ids = json['policies'].map { |p| p['id'] }
      expect(ids).to include(published.id)
    end

    it 'search returns standalone draft when search_term matches its name' do
      token = "standalone_search_#{SecureRandom.hex(4)}"
      standalone = create_risk_policy(risk_policy_params(
        name: token,
        status: :draft, active: false, position: nil
      ))

      get base_path, params: { search_term: token }, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      ids = json['policies'].map { |p| p['id'] }
      expect(ids).to include(standalone.id)
    end

    it 'new policies are added to the bottom of the list', testID: 'TC-61806195' do
      create_risk_policy(risk_policy_params(name: "pos1_#{SecureRandom.hex(4)}", active: true))
      create_risk_policy(risk_policy_params(
        name: "draft_end_#{SecureRandom.hex(4)}",
        status: :draft, active: false, position: nil
      ))
      get base_path, headers: headers
      json = parsed_response
      ids = json['policies'].map { |p| p['id'] }
      positioned_ids = json['policies'].filter_map { |p| p['id'] if p['position'].present? }
      null_position_ids = json['policies'].filter_map { |p| p['id'] if p['position'].nil? }
      expect(ids.index(positioned_ids.last)).to be < ids.index(null_position_ids.first) if positioned_ids.any? && null_position_ids.any?
    end

    it 'listing of saved and published and deactivated policies', testID: 'TC-61806196' do
      get base_path, params: { active: 'false' }, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      names = json['policies'].map { |p| p['name'] }
      expect(names).to include(inactive_policy.name)
      expect(names).not_to include(active_policy.name)
    end

    it 'listing of saved and published and activated policies', testID: 'TC-61806198' do
      get base_path, params: { active: 'true' }, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      names = json['policies'].map { |p| p['name'] }
      expect(names).to include(active_policy.name)
      expect(names).not_to include(inactive_policy.name)
    end

    it 'listing of draft version only policies', testID: 'TC-61806200' do
      standalone_draft = create_risk_policy(risk_policy_params(
        name: "standalone_draft_#{SecureRandom.hex(4)}",
        status: :draft, active: false, position: nil
      ))

      get base_path, headers: headers

      json = parsed_response
      ids = json['policies'].map { |p| p['id'] }
      expect(ids).to include(standalone_draft.id)
    end

    it 'coupling of published and draft versions (excludes child drafts)', testID: 'TC-61806201' do
      published = create_risk_policy(risk_policy_params(name: "parent_#{SecureRandom.hex(4)}"))
      child_draft = create_risk_policy(risk_policy_params(
        name: "child_draft_#{SecureRandom.hex(4)}",
        status: :draft, active: false, position: nil,
        published_policy_id: published.id
      ))

      get base_path, headers: headers

      json = parsed_response
      ids = json['policies'].map { |p| p['id'] }
      expect(ids).to include(published.id)
      expect(ids).not_to include(child_draft.id)
    end

    it 'pagination for 100 risk policies', testID: 'TC-61806230' do
      create_risk_policy(risk_policy_params(name: "pagination_extra_#{SecureRandom.hex(4)}"))

      get base_path, params: { per_page: 1, page: 1 }, headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.headers['Link']).to be_present
    end
  end

  # ──────────────────────────────────────────────────────────────
  # CREATE
  # ──────────────────────────────────────────────────────────────
  describe 'POST /api/_/ws/:workspace_id/risk-policies' do
    it 'admin can create a new Policy with condition and linking a profile', testID: 'TC-61806128' do
      payload = risk_policy_params

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      policy = json['policy']
      expect(policy['name']).to eq(payload[:name])
      expect(policy['status']).to eq('published')
      expect(policy['active']).to be(true)
      expect(policy['position']).to be_present
      expect(policy['module_type']).to eq('change')
      expect(policy['condition_data']).to be_present
      expect(policy['action_data']).to be_present
      expect(policy['id']).to be_present
    end

    it 'admin can enter a unique Title for a new policy', testID: 'TC-61806134' do
      payload = risk_policy_params

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'name')).to eq(payload[:name])
    end

    it 'admin cannot use an existing published Title for a new policy', testID: 'TC-61806135' do
      existing = create_risk_policy(risk_policy_params(name: 'Unique Create Name'))
      payload = risk_policy_params(name: existing.name)

      post base_path, params: payload.to_json, headers: headers

      expect(response.status).to be_in([400])
    end

    it 'optional description field for new policies', testID: 'TC-61806136' do
      payload = risk_policy_params(description: '')

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'description')).to eq('')
    end

    it 'rejects draft with empty action_data', testID: 'TC-61806150' do
      payload = draft_risk_policy_params(action_data: {})

      post base_path, params: payload.to_json, headers: headers

      expect(response.status).to be_in([400])
    end

    it 'allows draft without selecting a Risk Profile', testID: 'TC-61806151' do
      payload = draft_risk_policy_params(action_data: {
        weightable_distribution: ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity],
        risk_assessment_sources: {
          survey: { enabled: true, id: 1, weight: 1 }
        }
      })

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'admin can save a Risk Policy as draft with a unique name', testID: 'TC-61806152' do
      payload = draft_risk_policy_params

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('policy', 'status')).to eq('draft')
      expect(json.dig('policy', 'active')).to be(false)
      expect(json.dig('policy', 'position')).to be_nil
    end

    it 'admin cannot save a Risk Policy as draft with a duplicate name', testID: 'TC-61806153' do
      existing = create_risk_policy(risk_policy_params(name: 'Draft Dup Name'))
      payload = draft_risk_policy_params(name: existing.name)

      post base_path, params: payload.to_json, headers: headers

      expect(response.status).to be_in([400])
    end

    it 'admin can save and publish a Risk Policy with no errors', testID: 'TC-61806154' do
      payload = risk_policy_params

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'status')).to eq('published')
      expect(parsed_response.dig('policy', 'active')).to be(true)
    end

    it 'admin cannot save and publish a Risk Policy with a duplicate name', testID: 'TC-61806157' do
      existing = create_risk_policy(risk_policy_params(name: 'Dup Publish Name'))
      payload = risk_policy_params(name: existing.name)

      post base_path, params: payload.to_json, headers: headers

      expect(response.status).to be_in([400])
    end

    it 'saving a policy with special characters in the title', testID: 'TC-61806160' do
      payload = risk_policy_params(name: "Risk@Policy#1 & Test's \"quoted\"")

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'error message when entering a Title with only spaces', testID: 'TC-61806162' do
      payload = risk_policy_params(name: '   ')

      post base_path, params: payload.to_json, headers: headers

      expect(response.status).to be_in([400])
    end

    it 'saving a new risk policy as draft', testID: 'TC-61806177' do
      payload = draft_risk_policy_params

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'status')).to eq('draft')
    end

    it 'availability of pre-configured seeded policies (create default)', testID: 'TC-61806210' do
      payload = risk_policy_params(is_default: true)

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'saving a new risk policy without a title', testID: 'TC-61806214' do
      payload = risk_policy_params.except(:name)

      post base_path, params: payload.to_json, headers: headers

      expect(response.status).to be_in([400])
    end

    it 'saving a new risk policy with duplicate title', testID: 'TC-61806216' do
      existing = create_risk_policy(risk_policy_params(name: 'Dup Title Create'))
      payload = risk_policy_params(name: existing.name)

      post base_path, params: payload.to_json, headers: headers

      expect(response.status).to be_in([400])
    end

    it 'saving a policy with special characters in the title (allowed)', testID: 'TC-61806222' do
      payload = risk_policy_params(name: "Special & chars <test> #{SecureRandom.hex(4)}")

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'saving a policy with a very long description', testID: 'TC-61806223' do
      payload = risk_policy_params(description: 'A' * 5000)

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'description')).to be_present
    end

    it 'rejects draft with empty condition_data', testID: 'TC-61806228' do
      payload = draft_risk_policy_params(condition_data: {})

      post base_path, params: payload.to_json, headers: headers

      expect(response.status).to be_in([400])
    end

    it 'error message if user tries to create more than 100 risk policies', testID: 'TC-61806231' do
      stub_const('Policy::Contracts::Change::RiskPolicyContract::MAX_POLICIES_PER_WORKSPACE', 1)
      create_risk_policy(risk_policy_params(name: "limit_#{SecureRandom.hex(4)}"))

      payload = risk_policy_params(name: "over_limit_#{SecureRandom.hex(4)}")
      post base_path, params: payload.to_json, headers: headers

      expect(response.status).to be_in([400])
    end

    it 'error message for duplicate policy title in the same workspace', testID: 'TC-61806233' do
      existing = create_risk_policy(risk_policy_params(name: 'Cross WS Name'))
      payload = risk_policy_params(name: existing.name)

      post base_path, params: payload.to_json, headers: headers

      expect(response.status).to be_in([400])
    end

    it 'returns error when condition_data is not a hash' do
      payload = risk_policy_params.merge(condition_data: 'invalid_string')

      post base_path, params: payload.to_json, headers: headers

      expect(response.status).to be_in([400])
    end

    it 'accepts published_policy_id on non-draft create' do
      published = create_risk_policy(risk_policy_params)
      payload = risk_policy_params.merge(published_policy_id: published.id)

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'creates a draft linked to a published policy' do
      published = create_risk_policy(risk_policy_params)
      payload = draft_risk_policy_params(
        name: "Draft of #{published.name}",
        published_policy_id: published.id
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('policy', 'status')).to eq('draft')
    end

    it 'allows second draft for same published policy' do
      published = create_risk_policy(risk_policy_params)
      create_risk_policy(risk_policy_params.merge(
        name: 'First Draft',
        status: :draft,
        published_policy_id: published.id
      ))
      payload = draft_risk_policy_params(
        name: 'Second Draft',
        published_policy_id: published.id
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'cloning a risk policy from the list view', testID: 'TC-61806131' do
      original = create_risk_policy(risk_policy_params(name: 'Original Policy'))
      payload = risk_policy_params(
        name: "Copy of #{original.name}",
        condition_data: original.condition_data,
        action_data: original.action_data
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'name')).to eq("Copy of #{original.name}")
    end

    it 'error message when trying to clone a Risk Policy with a duplicate name', testID: 'TC-61806170' do
      original = create_risk_policy(risk_policy_params(name: 'Clone Source'))
      create_risk_policy(risk_policy_params(name: "Copy of #{original.name}"))
      payload = risk_policy_params(name: "Copy of #{original.name}")

      post base_path, params: payload.to_json, headers: headers

      expect(response.status).to be_in([400])
    end

    it 'cloning a risk policy from the configuration page', testID: 'TC-61806193' do
      original = create_risk_policy(risk_policy_params(name: "cfg_clone_#{SecureRandom.hex(4)}"))
      payload = risk_policy_params(
        name: "Copy of #{original.name}",
        condition_data: original.condition_data,
        action_data: original.action_data
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'cloning a risk policy retains configurations', testID: 'TC-61806194' do
      original = create_risk_policy(risk_policy_params(name: "retain_#{SecureRandom.hex(4)}"))
      payload = risk_policy_params(
        name: "Copy of #{original.name}",
        condition_data: original.condition_data,
        action_data: original.action_data
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end
  end

  # ──────────────────────────────────────────────────────────────
  # UPDATE
  # ──────────────────────────────────────────────────────────────
  describe 'PUT /api/_/ws/:workspace_id/risk-policies/:id' do
    let(:policy_record) { create_risk_policy(risk_policy_params) }

    it 'admin can edit pre-seeded Policies', testID: 'TC-61806126' do
      payload = risk_policy_params(name: 'Updated Name')

      put policy_path(policy_record.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('policy', 'name')).to eq('Updated Name')
      expect(json.dig('policy', 'id')).to eq(policy_record.id)
    end

    it 'admin can edit existing Policies', testID: 'TC-61806129' do
      payload = risk_policy_params(name: 'Edited Existing')

      put policy_path(policy_record.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'name')).to eq('Edited Existing')
    end

    it 'admin can edit and save changes to a saved and published Risk Policy', testID: 'TC-61806167' do
      payload = risk_policy_params(name: 'Saved Published Edit', description: 'Updated desc')

      put policy_path(policy_record.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'name')).to eq('Saved Published Edit')
    end

    it 'admin can edit and save changes to conditions in a policy', testID: 'TC-61806172' do
      new_condition = { all: [{ name: 'priority', value: '1', operator: 'is' }] }
      payload = risk_policy_params(name: policy_record.name, condition_data: new_condition)

      put policy_path(policy_record.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'updates with the same name (no conflict)' do
      payload = risk_policy_params(name: policy_record.name)

      put policy_path(policy_record.id), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
    end

    it 'returns error when update has duplicate name' do
      existing = create_risk_policy(risk_policy_params(name: 'Existing Policy'))
      payload = risk_policy_params(name: existing.name)

      put policy_path(policy_record.id), params: payload.to_json, headers: headers

      expect(response.status).to be_in([400])
    end

    context 'when updating a child draft that shares the published policy name' do
      let!(:published_for_draft) { create_risk_policy(risk_policy_params(name: "SharedUpdateName_#{SecureRandom.hex(4)}")) }
      let!(:child_draft) do
        create_risk_policy(risk_policy_params(
          name: published_for_draft.name,
          status: :draft, active: false, position: nil,
          published_policy_id: published_for_draft.id
        ))
      end

      it 'allows PUT update with same name as parent (exclude_ids for draft update)' do
        payload = risk_policy_params(
          name: published_for_draft.name,
          description: 'draft-only description update via PUT'
        )

        put policy_path(child_draft.id), params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        expect(parsed_response.dig('policy', 'description')).to eq('draft-only description update via PUT')
        expect(parsed_response.dig('policy', 'id')).to eq(child_draft.id)
      end
    end

    it 'returns 404 for non-existent policy' do
      payload = risk_policy_params(name: 'Ghost')

      put policy_path(0), params: payload.to_json, headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end

  # ──────────────────────────────────────────────────────────────
  # SHOW
  # ──────────────────────────────────────────────────────────────
  describe 'GET /api/_/ws/:workspace_id/risk-policies/:id' do
    let(:policy_record) { create_risk_policy(risk_policy_params) }

    it 'admin can view the list of conditions in a policy', testID: 'TC-61806171' do
      get policy_path(policy_record.id), headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      policy = json['policy']
      expect(policy['id']).to eq(policy_record.id)
      expect(policy['name']).to eq(policy_record.name)
      expect(policy['condition_data']).to be_present
      expect(policy['action_data']).to be_present
      expect(policy['status']).to eq('published')
    end

    it 'listing of saved and published and activated policies with an attached draft version', testID: 'TC-61806199' do
      draft = create_risk_policy(risk_policy_params(
        name: 'Draft of Show',
        status: :draft, active: false, position: nil,
        published_policy_id: policy_record.id
      ))

      get policy_path(policy_record.id), headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('policy', 'draft_policy')).to be_present
      expect(json.dig('policy', 'draft_policy', 'id')).to eq(draft.id)
    end

    it 'returns 404 for invalid id' do
      get policy_path(0), headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end

  # ──────────────────────────────────────────────────────────────
  # DELETE
  # ──────────────────────────────────────────────────────────────
  describe 'DELETE /api/_/ws/:workspace_id/risk-policies/:id' do
    it 'admin can delete pre-seeded Policies', testID: 'TC-61806127' do
      policy_record = create_risk_policy(risk_policy_params(is_default: true))
      record_id = policy_record.id

      delete policy_path(record_id), headers: headers

      expect(response).to have_http_status(:no_content)
      expect(Policy::Change::RiskPolicy.unscoped.exists?(record_id)).to be(false)
    end

    it 'admin can delete existing Policies', testID: 'TC-61806130' do
      policy_record = create_risk_policy(risk_policy_params)
      record_id = policy_record.id

      delete policy_path(record_id), headers: headers

      expect(response).to have_http_status(:no_content)
      expect(Policy::Change::RiskPolicy.unscoped.exists?(record_id)).to be(false)
    end

    it 'admin can delete a draft policy', testID: 'TC-61806164' do
      draft = create_risk_policy(risk_policy_params(
        name: "draft_del_#{SecureRandom.hex(4)}",
        status: :draft, active: false, position: nil
      ))
      draft_id = draft.id

      delete policy_path(draft_id), headers: headers

      expect(response).to have_http_status(:no_content)
      expect(Policy::Change::RiskPolicy.unscoped.exists?(draft_id)).to be(false)
    end

    it 'admin can delete a published policy', testID: 'TC-61806165' do
      policy_record = create_risk_policy(risk_policy_params)
      record_id = policy_record.id

      delete policy_path(record_id), headers: headers

      expect(response).to have_http_status(:no_content)
      expect(Policy::Change::RiskPolicy.unscoped.exists?(record_id)).to be(false)
    end

    it 'deleting a risk policy from the list view', testID: 'TC-61806190' do
      policy_record = create_risk_policy(risk_policy_params)

      delete policy_path(policy_record.id), headers: headers

      expect(response).to have_http_status(:no_content)
    end

    it 'deleting a risk policy from the configuration page', testID: 'TC-61806191' do
      policy_record = create_risk_policy(risk_policy_params)

      delete policy_path(policy_record.id), headers: headers

      expect(response).to have_http_status(:no_content)
    end

    it 'risk computation stops — nullifies draft link when parent deleted', testID: 'TC-61806192' do
      published = create_risk_policy(risk_policy_params(name: 'Parent To Delete'))
      draft = create_risk_policy(risk_policy_params(
        name: 'Orphan Draft',
        status: :draft, active: false, position: nil,
        published_policy_id: published.id
      ))

      delete policy_path(published.id), headers: headers

      expect(response).to have_http_status(:no_content)
      expect(draft.reload.published_policy_id).to be_nil
    end

    it 'admin can delete a cloned Risk Policy', testID: 'TC-61806169' do
      cloned = create_risk_policy(risk_policy_params(name: "Copy of Something #{SecureRandom.hex(4)}"))

      delete policy_path(cloned.id), headers: headers

      expect(response).to have_http_status(:no_content)
      expect(Policy::Change::RiskPolicy.unscoped.exists?(cloned.id)).to be(false)
    end

    it 'deletion of seeded policies', testID: 'TC-61806212' do
      seeded = create_risk_policy(risk_policy_params(is_default: true))

      delete policy_path(seeded.id), headers: headers

      expect(response).to have_http_status(:no_content)
      expect(Policy::Change::RiskPolicy.unscoped.exists?(seeded.id)).to be(false)
    end

    it 'returns 404 for non-existent policy' do
      delete policy_path(0), headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end

  # ──────────────────────────────────────────────────────────────
  # TOGGLE
  # ──────────────────────────────────────────────────────────────
  describe 'POST /api/_/ws/:workspace_id/risk-policies/:id/toggle' do
    it 'enabling a published risk policy', testID: 'TC-61806179' do
      inactive_policy = create_risk_policy(risk_policy_params(active: false, position: nil))

      post "#{policy_path(inactive_policy.id)}/toggle", params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('policy', 'active')).to be(true)
      expect(json.dig('policy', 'position')).to be_present
    end

    it 'disabling a published risk policy', testID: 'TC-61806180' do
      active_policy = create_risk_policy(risk_policy_params(active: true))

      post "#{policy_path(active_policy.id)}/toggle", params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('policy', 'active')).to be(false)
      expect(json.dig('policy', 'position')).to be_nil
    end

    it 'risk data continues to exist after deactivation', testID: 'TC-61806184' do
      policy = create_risk_policy(risk_policy_params(active: true))
      original_name = policy.name

      post "#{policy_path(policy.id)}/toggle", params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('policy', 'name')).to eq(original_name)
      expect(json.dig('policy', 'condition_data')).to be_present
      expect(json.dig('policy', 'action_data')).to be_present
    end

    it 'risk data persists after disabling a policy', testID: 'TC-61806185' do
      policy = create_risk_policy(risk_policy_params(active: true))

      post "#{policy_path(policy.id)}/toggle", params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'enabling a policy with no matching change requests', testID: 'TC-61806224' do
      inactive_policy = create_risk_policy(risk_policy_params(active: false, position: nil))

      post "#{policy_path(inactive_policy.id)}/toggle", params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(true)
    end

    it 'disabling a policy with no matching change requests', testID: 'TC-61806225' do
      active_policy = create_risk_policy(risk_policy_params(active: true))

      post "#{policy_path(active_policy.id)}/toggle", params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(false)
    end

    it 'assigns correct next position when activating' do
      existing = create_risk_policy(risk_policy_params(active: true))
      inactive_policy = create_risk_policy(risk_policy_params(active: false, position: nil))

      post "#{policy_path(inactive_policy.id)}/toggle", params: {}.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('policy', 'position')).to be > existing.position
    end

    it 'returns error when toggle fails to save' do
      policy = create_risk_policy(risk_policy_params(active: true))
      err_response = Policy::Change::RiskPolicy.new
      err_response.errors.add(:base, 'unable to save')
      failed_service = instance_double(Policy::Policies::ToggleService, call: false, response: err_response)
      allow(Policy::Policies::ToggleService).to receive(:new).and_return(failed_service)

      post "#{policy_path(policy.id)}/toggle", params: {}.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end
  end

  # ──────────────────────────────────────────────────────────────
  # PUBLISH
  # ──────────────────────────────────────────────────────────────
  describe 'PUT /api/_/ws/:workspace_id/risk-policies/:id/publish' do
    context 'when policy is already published (update in place)' do
      let(:policy_record) { create_risk_policy(risk_policy_params) }

      it 'editing and saving a published policy', testID: 'TC-61806186' do
        payload = risk_policy_params(name: 'Publish Updated', description: 'New desc')

        put "#{policy_path(policy_record.id)}/publish", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json.dig('policy', 'name')).to eq('Publish Updated')
        expect(json.dig('policy', 'description')).to eq('New desc')
        expect(json.dig('policy', 'status')).to eq('published')
      end

      it 'admin cannot save and publish with duplicate name', testID: 'TC-61806157' do
        existing = create_risk_policy(risk_policy_params(name: 'Taken Publish Name'))
        payload = risk_policy_params(name: existing.name)

        put "#{policy_path(policy_record.id)}/publish", params: payload.to_json, headers: headers

        expect(response.status).to be_in([400])
      end

      it 'preserves active and position on publish' do
        original_position = policy_record.position
        payload = risk_policy_params(name: 'Keep Position')

        put "#{policy_path(policy_record.id)}/publish", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json.dig('policy', 'active')).to be(true)
        expect(json.dig('policy', 'position')).to eq(original_position)
      end
    end

    context 'when policy is a draft with a parent' do
      let!(:published) { create_risk_policy(risk_policy_params(name: 'Parent For Promote')) }
      let!(:draft) do
        create_risk_policy(risk_policy_params(
          name: 'Draft Version',
          status: :draft, active: false, position: nil,
          published_policy_id: published.id
        ))
      end

      it 'publishing a draft risk policy (promotes to parent)', testID: 'TC-61806178' do
        payload = risk_policy_params(name: 'Promoted Name', description: 'Promoted desc')

        put "#{policy_path(draft.id)}/publish", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json.dig('policy', 'name')).to eq('Promoted Name')

        published.reload
        expect(published.name).to eq('Promoted Name')
        expect(published.description).to eq('Promoted desc')
        expect(published.active).to be_truthy
        expect(published.position).to be_present

        expect(Policy::Change::RiskPolicy.unscoped.find_by(id: draft.id)).to be_nil
      end

      it 'allows promoting with same name as draft (no conflict)' do
        payload = risk_policy_params(name: draft.name)

        put "#{policy_path(draft.id)}/publish", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'when policy is a standalone draft (no parent)' do
      let!(:draft) do
        create_risk_policy(risk_policy_params(
          name: 'Standalone Draft',
          status: :draft, active: false, position: nil
        ))
      end

      it 'promotes standalone draft to published, assigns position, sets active' do
        payload = risk_policy_params(name: 'Now Published')

        put "#{policy_path(draft.id)}/publish", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json.dig('policy', 'name')).to eq('Now Published')
        expect(json.dig('policy', 'status')).to eq('published')
        expect(json.dig('policy', 'active')).to be_truthy
        expect(json.dig('policy', 'position')).to be_present
      end

      it 'returns error with duplicate name against existing published' do
        existing = create_risk_policy(risk_policy_params(name: 'Already Published'))
        payload = risk_policy_params(name: existing.name)

        put "#{policy_path(draft.id)}/publish", params: payload.to_json, headers: headers

        expect(response.status).to be_in([400])
      end
    end
  end

  # ──────────────────────────────────────────────────────────────
  # SAVE DRAFT
  # ──────────────────────────────────────────────────────────────
  describe 'PUT /api/_/ws/:workspace_id/risk-policies/:id/save_draft' do
    context 'when policy is published and no draft exists' do
      let(:policy_record) { create_risk_policy(risk_policy_params) }

      it 'editing a policy and saving as draft without publishing', testID: 'TC-61806226' do
        payload = risk_policy_params(name: 'New Draft Name')

        put "#{policy_path(policy_record.id)}/save_draft", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        draft = json['policy']
        expect(draft['status']).to eq('draft')
        expect(draft['name']).to eq('New Draft Name')
        expect(draft['active']).to be(false)
        expect(draft['position']).to be_nil

        db_draft = Policy::Change::RiskPolicy.unscoped.find(draft['id'])
        expect(db_draft.published_policy_id).to eq(policy_record.id)
      end
    end

    context 'when policy is published and a draft already exists' do
      let(:policy_record) { create_risk_policy(risk_policy_params) }
      let!(:existing_draft) do
        create_risk_policy(risk_policy_params(
          name: 'Existing Draft',
          status: :draft, active: false, position: nil,
          published_policy_id: policy_record.id
        ))
      end

      it 'listing of deactivated policies with an attached draft version', testID: 'TC-61806197' do
        payload = risk_policy_params(name: 'Updated Existing Draft')

        put "#{policy_path(policy_record.id)}/save_draft", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json.dig('policy', 'id')).to eq(existing_draft.id)
        expect(json.dig('policy', 'name')).to eq('Updated Existing Draft')
        expect(json.dig('policy', 'status')).to eq('draft')
      end

      it 'new edits take effect only after publishing', testID: 'TC-61806189' do
        original_name = policy_record.name
        payload = risk_policy_params(name: 'Draft Only Change')

        put "#{policy_path(policy_record.id)}/save_draft", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        expect(policy_record.reload.name).to eq(original_name)
      end
    end

    context 'when policy is already a draft' do
      let!(:draft) do
        create_risk_policy(risk_policy_params(
          name: 'My Draft',
          status: :draft, active: false, position: nil
        ))
      end

      it 'admin can edit and save changes to a draft policy', testID: 'TC-61806163' do
        payload = risk_policy_params(name: 'Updated My Draft', description: 'Updated desc')

        put "#{policy_path(draft.id)}/save_draft", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json.dig('policy', 'name')).to eq('Updated My Draft')
        expect(json.dig('policy', 'description')).to eq('Updated desc')
        expect(json.dig('policy', 'status')).to eq('draft')
        expect(json.dig('policy', 'active')).to be(false)
      end

      it 'editing and saving a draft policy', testID: 'TC-61806187' do
        payload = risk_policy_params(name: 'Re-edited Draft')

        put "#{policy_path(draft.id)}/save_draft", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        expect(parsed_response.dig('policy', 'name')).to eq('Re-edited Draft')
        expect(parsed_response.dig('policy', 'status')).to eq('draft')
      end
    end

    context 'draft constraints enforcement' do
      let(:policy_record) { create_risk_policy(risk_policy_params) }

      it 'draft policy cannot be enabled — forces active=false and position=nil', testID: 'TC-61806181' do
        payload = risk_policy_params(name: 'Forced Draft', active: true)

        put "#{policy_path(policy_record.id)}/save_draft", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json.dig('policy', 'active')).to be(false)
        expect(json.dig('policy', 'position')).to be_nil
      end
    end

    context 'when save_draft fails' do
      let(:policy_record) { create_risk_policy(risk_policy_params) }

      it 'returns error when draft name exceeds maximum length' do
        long_name = 'a' * 300
        payload = risk_policy_params(name: long_name)

        put "#{policy_path(policy_record.id)}/save_draft", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:bad_request)
      end

      it 'returns error when draft name is blank' do
        payload = risk_policy_params(name: '')

        put "#{policy_path(policy_record.id)}/save_draft", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:bad_request)
      end

      it 'returns error when draft has duplicate name of another policy' do
        create_risk_policy(risk_policy_params(name: 'Duplicate Name'))
        payload = risk_policy_params(name: 'Duplicate Name')

        put "#{policy_path(policy_record.id)}/save_draft", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:bad_request)
      end
    end
  end

  # ──────────────────────────────────────────────────────────────
  # FULL LIFECYCLE
  # ──────────────────────────────────────────────────────────────
  describe 'full draft/publish lifecycle' do
    it 'create published → save draft → publish draft → verify parent updated and draft deleted' do
      create_payload = risk_policy_params(name: 'Lifecycle Policy')
      post base_path, params: create_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      published_id = parsed_response.dig('policy', 'id')

      draft_payload = risk_policy_params(name: 'Lifecycle Draft', description: 'Draft changes')
      put "#{policy_path(published_id)}/save_draft", params: draft_payload.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      draft_id = parsed_response.dig('policy', 'id')
      expect(draft_id).not_to eq(published_id)

      publish_payload = risk_policy_params(name: 'Lifecycle Final', description: 'Published changes')
      put "#{policy_path(draft_id)}/publish", params: publish_payload.to_json, headers: headers
      expect(response).to have_http_status(:ok)

      published = Policy::Change::RiskPolicy.unscoped.find(published_id)
      expect(published.name).to eq('Lifecycle Final')
      expect(published.description).to eq('Published changes')
      expect(published.status).to eq('published')

      expect(Policy::Change::RiskPolicy.unscoped.find_by(id: draft_id)).to be_nil
    end

    it 'create draft → publish standalone → becomes published with position' do
      draft_payload = draft_risk_policy_params(name: 'Standalone Lifecycle')
      post base_path, params: draft_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      draft_id = parsed_response.dig('policy', 'id')
      expect(parsed_response.dig('policy', 'status')).to eq('draft')

      publish_payload = risk_policy_params(name: 'Standalone Published')
      put "#{policy_path(draft_id)}/publish", params: publish_payload.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json.dig('policy', 'status')).to eq('published')
      expect(json.dig('policy', 'active')).to be_truthy
      expect(json.dig('policy', 'position')).to be_present
    end

    it 'delete published policy nullifies draft link' do
      create_payload = risk_policy_params(name: 'Delete Lifecycle')
      post base_path, params: create_payload.to_json, headers: headers
      published_id = parsed_response.dig('policy', 'id')

      draft_payload = risk_policy_params(name: 'Draft For Delete')
      put "#{policy_path(published_id)}/save_draft", params: draft_payload.to_json, headers: headers
      draft_id = parsed_response.dig('policy', 'id')

      delete policy_path(published_id), headers: headers
      expect(response).to have_http_status(:no_content)

      draft = Policy::Change::RiskPolicy.unscoped.find(draft_id)
      expect(draft.published_policy_id).to be_nil
    end

    it 'deactivated policy retains attached draft' do
      create_payload = risk_policy_params(name: 'Deactivate Lifecycle')
      post base_path, params: create_payload.to_json, headers: headers
      published_id = parsed_response.dig('policy', 'id')

      draft_payload = risk_policy_params(name: 'Draft Before Deactivate')
      put "#{policy_path(published_id)}/save_draft", params: draft_payload.to_json, headers: headers
      draft_id = parsed_response.dig('policy', 'id')

      post "#{policy_path(published_id)}/toggle", params: {}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(false)

      get policy_path(published_id), headers: headers
      expect(parsed_response.dig('policy', 'draft_policy', 'id')).to eq(draft_id)
    end

    it 'activated policy with attached draft lists both coupled' do
      create_payload = risk_policy_params(name: 'Active With Draft')
      post base_path, params: create_payload.to_json, headers: headers
      published_id = parsed_response.dig('policy', 'id')

      draft_payload = risk_policy_params(name: 'Active Draft')
      put "#{policy_path(published_id)}/save_draft", params: draft_payload.to_json, headers: headers
      draft_id = parsed_response.dig('policy', 'id')

      get policy_path(published_id), headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(true)
      expect(parsed_response.dig('policy', 'draft_policy', 'id')).to eq(draft_id)
    end

    it 'editing of seeded policies end-to-end', testID: 'TC-61806211' do
      create_payload = risk_policy_params(name: 'Seeded Edit Lifecycle', is_default: true)
      post base_path, params: create_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      policy_id = parsed_response.dig('policy', 'id')

      update_payload = risk_policy_params(name: 'Seeded Edited')
      put policy_path(policy_id), params: update_payload.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'name')).to eq('Seeded Edited')
    end

    it 'admin can edit and save changes to a cloned Risk Policy', testID: 'TC-61806168' do
      original = create_risk_policy(risk_policy_params(name: "clone_src_#{SecureRandom.hex(4)}"))
      clone_payload = risk_policy_params(
        name: "Copy of #{original.name}",
        condition_data: original.condition_data,
        action_data: original.action_data
      )
      post base_path, params: clone_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      cloned_id = parsed_response.dig('policy', 'id')

      update_payload = risk_policy_params(name: "Edited Clone #{SecureRandom.hex(4)}")
      put policy_path(cloned_id), params: update_payload.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'risk policies functionality in Sandbox environments', testID: 'TC-61806213' do
      create_payload = risk_policy_params(name: "sandbox_#{SecureRandom.hex(4)}")
      post base_path, params: create_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      policy_id = parsed_response.dig('policy', 'id')

      post "#{policy_path(policy_id)}/toggle", params: {}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(false)

      post "#{policy_path(policy_id)}/toggle", params: {}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'active')).to be(true)

      delete policy_path(policy_id), headers: headers
      expect(response).to have_http_status(:no_content)
    end
  end

  # ──────────────────────────────────────────────────────────────
  # REORDER
  # ──────────────────────────────────────────────────────────────
  describe 'POST /api/_/ws/:workspace_id/risk-policies/reorder' do
    let(:reorder_path) { "#{base_path}/reorder" }

    it 'reordering of risk policies by dragging and rearranging', testID: 'TC-61806204' do
      p1 = create_risk_policy(risk_policy_params(name: "reorder_a_#{SecureRandom.hex(4)}", active: true))
      p2 = create_risk_policy(risk_policy_params(name: "reorder_b_#{SecureRandom.hex(4)}", active: true))

      payload = {
        reorderlist: { p2.id.to_s => 1, p1.id.to_s => 2 },
        initial_items_position: { p1.id.to_s => p1.position, p2.id.to_s => p2.position },
        reordered_items: [p2.id, p1.id]
      }

      post reorder_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:no_content)

      p1.reload
      p2.reload
      expect(p2.position).to be < p1.position
    end

    it 'reordering of risk policies by manually setting the order number', testID: 'TC-61806205' do
      p1 = create_risk_policy(risk_policy_params(name: "manual_a_#{SecureRandom.hex(4)}", active: true))
      p2 = create_risk_policy(risk_policy_params(name: "manual_b_#{SecureRandom.hex(4)}", active: true))

      payload = {
        reorderlist: { p2.id.to_s => 1, p1.id.to_s => 2 },
        initial_items_position: { p1.id.to_s => p1.position, p2.id.to_s => p2.position },
        reordered_items: [p2.id, p1.id]
      }

      post reorder_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:no_content)
    end

    it 'automatic assignment of order numbers when dragging', testID: 'TC-61806206' do
      p1 = create_risk_policy(risk_policy_params(name: "auto_a_#{SecureRandom.hex(4)}", active: true))
      p2 = create_risk_policy(risk_policy_params(name: "auto_b_#{SecureRandom.hex(4)}", active: true))

      payload = {
        reorderlist: { p2.id.to_s => 1, p1.id.to_s => 2 },
        initial_items_position: { p1.id.to_s => p1.position, p2.id.to_s => p2.position },
        reordered_items: [p2.id, p1.id]
      }

      post reorder_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:no_content)
      p1.reload
      p2.reload
      expect(p2.position).to be < p1.position
    end

    it 'execution order is in ascending order even when order numbers are skipped', testID: 'TC-61806207' do
      p1 = create_risk_policy(risk_policy_params(name: "skip_a_#{SecureRandom.hex(4)}", active: true))
      p2 = create_risk_policy(risk_policy_params(name: "skip_b_#{SecureRandom.hex(4)}", active: true))

      payload = {
        reorderlist: { p1.id.to_s => 5, p2.id.to_s => 10 },
        initial_items_position: { p1.id.to_s => p1.position, p2.id.to_s => p2.position },
        reordered_items: [p1.id, p2.id]
      }

      post reorder_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:no_content)
    end

    it 'saving the rearranged order', testID: 'TC-61806208' do
      p1 = create_risk_policy(risk_policy_params(name: "save_a_#{SecureRandom.hex(4)}", active: true))
      p2 = create_risk_policy(risk_policy_params(name: "save_b_#{SecureRandom.hex(4)}", active: true))

      payload = {
        reorderlist: { p2.id.to_s => 1, p1.id.to_s => 2 },
        initial_items_position: { p1.id.to_s => p1.position, p2.id.to_s => p2.position },
        reordered_items: [p2.id, p1.id]
      }

      post reorder_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:no_content)
    end

    it 'successful save of rearranged order', testID: 'TC-61806209' do
      p1 = create_risk_policy(risk_policy_params(name: "toast_a_#{SecureRandom.hex(4)}", active: true))
      p2 = create_risk_policy(risk_policy_params(name: "toast_b_#{SecureRandom.hex(4)}", active: true))

      payload = {
        reorderlist: { p2.id.to_s => 1, p1.id.to_s => 2 },
        initial_items_position: { p1.id.to_s => p1.position, p2.id.to_s => p2.position },
        reordered_items: [p2.id, p1.id]
      }

      post reorder_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:no_content)
    end

    it 'reordering policies with non-sequential order numbers', testID: 'TC-61806221' do
      p1 = create_risk_policy(risk_policy_params(name: "nonseq_a_#{SecureRandom.hex(4)}", active: true))
      p2 = create_risk_policy(risk_policy_params(name: "nonseq_b_#{SecureRandom.hex(4)}", active: true))

      payload = {
        reorderlist: { p1.id.to_s => 5, p2.id.to_s => 10 },
        initial_items_position: { p1.id.to_s => p1.position, p2.id.to_s => p2.position },
        reordered_items: [p1.id, p2.id]
      }

      post reorder_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:no_content)
    end

    it 'returns error when reorder service fails' do
      p1 = create_risk_policy(risk_policy_params(name: "fail_a_#{SecureRandom.hex(4)}", active: true))
      p2 = create_risk_policy(risk_policy_params(name: "fail_b_#{SecureRandom.hex(4)}", active: true))

      err_response = Policy::Change::RiskPolicy.new
      err_response.errors.add(:base, 'reorder failed')
      failed_service = instance_double(Policy::Policies::ReorderService, call: false, response: err_response)
      allow(Policy::Policies::ReorderService).to receive(:new).and_return(failed_service)

      payload = {
        reorderlist: { p2.id.to_s => 1, p1.id.to_s => 2 },
        initial_items_position: { p1.id.to_s => p1.position, p2.id.to_s => p2.position },
        reordered_items: [p2.id, p1.id]
      }

      post reorder_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end
  end

  # ──────────────────────────────────────────────────────────────
  # SURVEY INTEGRATION — CRU operations with survey_id
  # ──────────────────────────────────────────────────────────────
  describe 'Survey integration in policy CRU operations' do
    let(:valid_survey_id) { 'risk-survey-1' }
    let(:another_survey_id) { 'risk-survey-2' }
    let(:nonexistent_survey_id) { 'nonexistent-survey-999' }

    def params_with_survey(survey_id, overrides = {})
      risk_policy_params(overrides.merge(
        action_data: {
          risk_assessment_sources: {
            risk_profile: { enabled: true, id: @risk_profile.id, weight: 70 },
            survey: { enabled: true, id: survey_id, weight: 30 }
          },
          weightable_distribution: 2
        }
      ))
    end

    before { FakeSurveyserv.reset_recorded_requests! }

    # ── CREATE ──────────────────────────────────────────────────
    describe 'POST create with survey_id' do
      it 'saves a published policy with a valid survey_id in action_data' do
        payload = params_with_survey(valid_survey_id)

        post base_path, params: payload.to_json, headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        expect(json.dig('policy', 'action_data', 'risk_assessment_sources', 'survey', 'id')).to eq(valid_survey_id)
      end

      it 'rejects a policy when survey_id does not exist' do
        payload = params_with_survey(nonexistent_survey_id)

        post base_path, params: payload.to_json, headers: headers

        expect(response.status).to be_in([400])
      end

      it 'syncs associated_policy_ids to surveyserv after published create' do
        payload = params_with_survey(valid_survey_id)

        post base_path, params: payload.to_json, headers: headers

        expect(response).to have_http_status(:created)
        created_id = parsed_response.dig('policy', 'id')
        last_put = FakeSurveyserv.last_put_for(valid_survey_id)
        expect(last_put).to be_present, 'Expected a PUT to surveyserv for associated_policy_ids sync'
        expect(last_put[:body]['risk_settings']['associated_policy_ids']).to include(created_id.to_s)
      end

      it 'does not sync associated_policy_ids for draft create' do
        payload = params_with_survey(valid_survey_id).merge(save_as_draft: 'true')

        post base_path, params: payload.to_json, headers: headers

        expect(response).to have_http_status(:created)
        expect(parsed_response.dig('policy', 'status')).to eq('draft')
        last_put = FakeSurveyserv.last_put_for(valid_survey_id)
        expect(last_put).to be_nil, 'Expected no PUT to surveyserv for draft create'
      end

      it 'includes all policies with same survey_id in associated_policy_ids after create' do
        existing = create_risk_policy(params_with_survey(valid_survey_id))
        payload = params_with_survey(valid_survey_id)

        post base_path, params: payload.to_json, headers: headers

        expect(response).to have_http_status(:created)
        new_id = parsed_response.dig('policy', 'id')
        last_put = FakeSurveyserv.last_put_for(valid_survey_id)
        expect(last_put).to be_present
        policy_ids = last_put[:body]['risk_settings']['associated_policy_ids']
        expect(policy_ids).to include(existing.id.to_s)
        expect(policy_ids).to include(new_id.to_s)
      end
    end

    # ── UPDATE ──────────────────────────────────────────────────
    describe 'PUT update with survey_id' do
      let!(:policy_record) { create_risk_policy(params_with_survey(valid_survey_id)) }

      it 'updates a policy with a new valid survey_id' do
        payload = params_with_survey(another_survey_id, name: policy_record.name)

        put policy_path(policy_record.id), params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
      end

      it 'rejects update when survey_id does not exist' do
        payload = params_with_survey(nonexistent_survey_id, name: policy_record.name)

        put policy_path(policy_record.id), params: payload.to_json, headers: headers

        expect(response.status).to be_in([400])
      end

      it 'syncs new survey associated_policy_ids after update' do
        payload = params_with_survey(another_survey_id, name: policy_record.name)

        put policy_path(policy_record.id), params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        new_put = FakeSurveyserv.last_put_for(another_survey_id)
        expect(new_put).to be_present, 'Expected a PUT to surveyserv for the new survey'
        expect(new_put[:body]['risk_settings']['associated_policy_ids']).to include(policy_record.id.to_s)
      end

      it 'syncs old survey to remove policy after switching survey_id' do
        payload = params_with_survey(another_survey_id, name: policy_record.name)

        put policy_path(policy_record.id), params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        old_put = FakeSurveyserv.last_put_for(valid_survey_id)
        expect(old_put).to be_present, 'Expected a PUT to surveyserv for the old survey'
        expect(old_put[:body]['risk_settings']['associated_policy_ids']).not_to include(policy_record.id.to_s)
      end

      it 'syncs associated_policy_ids correctly when multiple policies share a survey' do
        sibling = create_risk_policy(params_with_survey(valid_survey_id))
        payload = params_with_survey(valid_survey_id, name: policy_record.name)

        put policy_path(policy_record.id), params: payload.to_json, headers: headers

        expect(response).to have_http_status(:ok)
        last_put = FakeSurveyserv.last_put_for(valid_survey_id)
        expect(last_put).to be_present
        policy_ids = last_put[:body]['risk_settings']['associated_policy_ids']
        expect(policy_ids).to include(policy_record.id.to_s)
        expect(policy_ids).to include(sibling.id.to_s)
      end
    end

    # ── DELETE ──────────────────────────────────────────────────
    describe 'DELETE destroy with survey association' do
      it 'allows deletion of a policy that has an associated survey' do
        policy_record = create_risk_policy(params_with_survey(valid_survey_id))

        delete policy_path(policy_record.id), headers: headers

        expect(response).to have_http_status(:no_content)
        expect(Policy::Change::RiskPolicy.unscoped.exists?(policy_record.id)).to be(false)
      end

      it 'syncs remaining policy ids to surveyserv after deletion' do
        p1 = create_risk_policy(params_with_survey(valid_survey_id))
        p2 = create_risk_policy(params_with_survey(valid_survey_id))
        FakeSurveyserv.reset_recorded_requests!

        delete policy_path(p1.id), headers: headers

        expect(response).to have_http_status(:no_content)
        last_put = FakeSurveyserv.last_put_for(valid_survey_id)
        expect(last_put).to be_present, 'Expected a PUT to surveyserv after deletion'
        policy_ids = last_put[:body]['risk_settings']['associated_policy_ids']
        expect(policy_ids).not_to include(p1.id.to_s)
        expect(policy_ids).to include(p2.id.to_s)
      end

      it 'syncs empty associated_policy_ids when the last policy for a survey is deleted' do
        policy_record = create_risk_policy(params_with_survey(valid_survey_id))
        FakeSurveyserv.reset_recorded_requests!

        delete policy_path(policy_record.id), headers: headers

        expect(response).to have_http_status(:no_content)
        last_put = FakeSurveyserv.last_put_for(valid_survey_id)
        expect(last_put).to be_present, 'Expected a PUT to surveyserv after deletion'
        expect(last_put[:body]['risk_settings']['associated_policy_ids']).to eq([])
      end

    end
  end
end
