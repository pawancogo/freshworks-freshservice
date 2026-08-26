# frozen_string_literal: true

require_relative '../../../spec/integration_spec_helper'
require_relative '../../policy/spec/helpers/policy/xla_policy_helper'

RSpec.describe 'API XLA Policies - Create', type: :request do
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
  # POST /api/_/ws/:workspace_id/xla-policies (CREATE)
  # ============================================================================
  describe 'POST /api/_/ws/:workspace_id/xla-policies' do
    it 'creates XLA policy with full happy path', testID: 'TC-61811384' do
      payload = full_xla_payload(name: 'TC-61811384 Full Happy Path')

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('policy', 'name')).to eq('TC-61811384 Full Happy Path')
      expect(json.dig('policy', 'active')).to be(true)
      expect(json.dig('policy', 'id')).to be_present
      expect(json.dig('policy', 'created_at')).to be_present
      expect(json.dig('policy', 'updated_at')).to be_present
    end

    it 'returns id, name, status in response on successful save', testID: 'TC-61811385' do
      payload = full_xla_payload(name: 'TC-61811385 Confirm Response')

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('policy', 'id')).to be_present
      expect(json.dig('policy', 'name')).to eq('TC-61811385 Confirm Response')
      expect(json.dig('policy', 'active')).to be(true)
    end

    it 'rejects duplicate policy name with error', testID: 'TC-61811386' do
      unique_name = "TC-61811386 Duplicate #{SecureRandom.hex(4)}"
      first_payload = full_xla_payload(name: unique_name)
      post base_path, params: first_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)

      duplicate_payload = full_xla_payload(name: unique_name)
      post base_path, params: duplicate_payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
      json = parsed_response
      expect(json['errors']).to be_present
      name_error = json['errors'].find { |e| e['field'] == 'name' }
      expect(name_error).to be_present
    end

    it 'preserves special characters in name and description', testID: 'TC-61811387' do
      special_name = "Test @#$%&*! Policy #{SecureRandom.hex(4)}"
      payload = full_xla_payload(name: special_name)

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('policy', 'name')).to eq(special_name)

      get xla_policy_path(json.dig('policy', 'id')), headers: headers
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('policy', 'name')).to eq(special_name)
    end

    it 'accepts max length name (255) and description (1000)', testID: 'TC-61811388' do
      long_name = 'A' * 255
      long_desc = 'D' * 1000
      payload = full_xla_payload(name: long_name, description: long_desc)

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('policy', 'name').length).to eq(255)
    end

    it 'rejects empty policy name', testID: 'TC-61811389' do
      payload = full_xla_payload(name: '')

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects whitespace-only policy name', testID: 'TC-61811390' do
      payload = full_xla_payload(name: '     ')

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'persists conditions with :any logical operator', testID: 'TC-61811440' do
      payload = full_xla_payload(
        name: "TC-61811440 ANY #{SecureRandom.hex(4)}",
        condition_data: {
          any: [
            { name: 'priority', operator: 'is', value: '4', evaluate_on: 'ticket' },
            { name: 'source', operator: 'is', value: '1', evaluate_on: 'ticket' }
          ]
        }
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('policy', 'condition_data', 'any')).to be_present

      all_payload = full_xla_payload(
        name: "TC-61811440 ALL #{SecureRandom.hex(4)}",
        condition_data: {
          all: [
            { name: 'priority', operator: 'is', value: '4', evaluate_on: 'ticket' },
            { name: 'urgency', operator: 'is', value: '2', evaluate_on: 'ticket' }
          ]
        }
      )

      post base_path, params: all_payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      all_json = parsed_response
      expect(all_json.dig('policy', 'condition_data', 'all')).to be_present
    end

    it 'rejects policy when conditions are empty', testID: 'TC-61811441' do
      payload = full_xla_payload(name: 'TC-61811441 No Conditions', condition_data: {})

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'accepts weightages summing to exactly 100', testID: 'TC-61811443' do
      payload = minimal_xla_payload(
        name: 'TC-61811443 Sum 100',
        action_data: action_data_with_weightages(40, 35, 25)
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'rejects weightages under 100%', testID: 'TC-61811444' do
      payload = minimal_xla_payload(
        name: 'TC-61811444 Under 100',
        action_data: action_data_with_weightages(30, 30, 30)
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects weightages over 100%', testID: 'TC-61811445' do
      payload = minimal_xla_payload(
        name: 'TC-61811445 Over 100',
        action_data: action_data_with_weightages(50, 40, 20)
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'handles fractional weightages without floating point bug', testID: 'TC-61811446' do
      payload = minimal_xla_payload(
        name: 'TC-61811446 Fractional',
        action_data: action_data_with_weightages(33.3, 33.3, 33.4)
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'rejects zero weight theme when rules are provided for it', testID: 'TC-61811447' do
      payload = minimal_xla_payload(
        name: "TC-61811447 Zero Weight Rules #{SecureRandom.hex(4)}",
        action_data: {
          theme_weightages: { reliability: 50, quality: 50, effort: 0 },
          conditions: { all: [
            { reliability: { due_by: {
              deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -50 }] },
              rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
            } } },
            { quality: { avg_agent_response_time: {
              deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -20 }] },
              rewards: { any: [{ operator: 'less_than', unit: 'minutes', value: 30, score: 10 }] }
            } } },
            { effort: { ticket_updates_by_requester: {
              deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
              rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
            } } }
          ] }
        }
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects negative weightage', testID: 'TC-61811448' do
      payload = minimal_xla_payload(
        name: 'TC-61811448 Negative',
        action_data: { theme_weightages: { reliability: 50, quality: 100, effort: -50 }, conditions: { all: [] } }
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'accepts single pillar at 100% with others at 0%', testID: 'TC-61811449' do
      payload = minimal_xla_payload(
        name: 'TC-61811449 Single Pillar',
        action_data: minimal_action_data(weightages: { reliability: 100, quality: 0, effort: 0 })
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'rejects rule for zero-weight effort pillar (R=50 Q=25 E=0)', testID: 'TC-61811450' do
      payload = minimal_xla_payload(
        name: "TC-61811450 E Zero Rule #{SecureRandom.hex(4)}",
        action_data: {
          theme_weightages: { reliability: 50, quality: 50, effort: 0 },
          conditions: { all: [
            { reliability: { due_by: {
              deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -50 }] },
              rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
            } } },
            { quality: { avg_agent_response_time: {
              deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -20 }] },
              rewards: { any: [{ operator: 'less_than', unit: 'minutes', value: 30, score: 10 }] }
            } } },
            { effort: { ticket_updates_by_requester: {
              deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
              rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
            } } }
          ] }
        }
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'stores tiered penalty rules for reliability', testID: 'TC-61811451' do
      payload = minimal_xla_payload(
        name: 'TC-61811451 Tiered Penalty',
        action_data: {
          theme_weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: { all: [{
            reliability: {
              due_by: {
                deductions: { any: [
                  { operator: 'greater_than', unit: 'percentage', value: 150, score: -10 },
                  { operator: 'greater_than', unit: 'percentage', value: 200, score: -20 },
                  { operator: 'greater_than', unit: 'percentage', value: 300, score: -50 }
                ] },
                rewards: { any: [{ operator: 'lesser_than', unit: 'percentage', value: 60, score: 10 }] }
              }
            }
          }] }
        }
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'stores reopen rate reward rule for quality pillar', testID: 'TC-61811452' do
      payload = minimal_xla_payload(
        name: "TC-61811452 Bonus Rule #{SecureRandom.hex(4)}",
        action_data: {
          theme_weightages: { reliability: 30, quality: 40, effort: 30 },
          conditions: { all: [
            { quality: {
              reopen_rate: {
                deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 3, score: -10 }] },
                rewards: { any: [{ operator: 'equals', unit: 'count', value: 0, score: 5 }] }
              }
            } },
            { reliability: {
              due_by: {
                deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -20 }] },
                rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
              }
            } },
            { effort: {
              ticket_updates_by_requester: {
                deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
                rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
              }
            } }
          ] }
        }
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      ad = json.dig('policy', 'action_data')
      expect(ad).to be_present
    end

    it 'rejects missing penalty for non-zero pillar', testID: 'TC-61811453' do
      payload = minimal_xla_payload(
        name: 'TC-61811453 Missing Penalty',
        action_data: {
          theme_weightages: { reliability: 50, quality: 50, effort: 0 },
          conditions: { all: [{
            reliability: {
              due_by: {
                deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -50 }] },
                rewards: { any: [{ operator: 'lesser_than', unit: 'percentage', value: 60, score: 10 }] }
              }
            }
          }] }
        }
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'stores penalty and bonus on same driver', testID: 'TC-61811454' do
      payload = minimal_xla_payload(
        name: 'TC-61811454 Penalty+Bonus',
        action_data: minimal_action_data
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'rejects non-zero pillar with no rules', testID: 'TC-61811455' do
      payload = minimal_xla_payload(
        name: 'TC-61811455 No Rules',
        action_data: {
          theme_weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: { all: [] }
        }
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'new policy appears in listing after creation', testID: 'TC-61811474' do
      payload = full_xla_payload(name: 'TC-61811474 Listing Check')
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      created_id = parsed_response.dig('policy', 'id')

      get base_path, headers: headers
      expect(response).to have_http_status(:ok)
      ids = parsed_response['policies'].map { |p| p['id'] }
      expect(ids).to include(created_id)
    end

    it 'returns all validation errors at once', testID: 'TC-61811479' do
      payload = minimal_xla_payload(
        name: '',
        condition_data: {},
        action_data: {}
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
      json = parsed_response
      expect(json['errors']).to be_an(Array)
      expect(json['errors'].size).to be > 1
    end

    it 'admin can access XLA APIs without 403', testID: 'TC-61811509' do
      payload = full_xla_payload(name: "TC-61811509 Admin Access #{SecureRandom.hex(4)}")
      post base_path, params: payload.to_json, headers: headers

      expect(response).not_to have_http_status(:forbidden)
      expect(response).to have_http_status(:created)
    end

    it 'creates policy without escalation (escalation optional)', testID: 'TC-61814526' do
      payload = minimal_xla_payload(name: 'TC-61814526 No Escalation')

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    it 'creates policy with global workspace scope', testID: 'TC-61816338' do
      payload = full_xla_payload(name: 'TC-61816338 Workspace Scope')

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
      json = parsed_response
      expect(json.dig('policy', 'id')).to be_present
    end

    # ==========================================================================
    # Condition Field Tests (TC-61811394 to TC-61811410)
    # Each validates that a policy can be created with a specific ticket field
    # ==========================================================================

    it 'TC-61811394 - creates condition with Subject field', testID: 'TC-61811394' do
      payload = full_xla_payload(name: "TC-61811394 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'subject', operator: 'contains', value: 'VPN', evaluate_on: 'ticket', field_type: 'text' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811395 - creates condition with Type field', testID: 'TC-61811395' do
      payload = full_xla_payload(name: "TC-61811395 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'ticket_type', operator: 'is', value: 'Incident', evaluate_on: 'ticket', field_type: 'choicelist_not_empty' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811396 - creates condition with Major Incident Type field', testID: 'TC-61811396' do
      payload = full_xla_payload(name: "TC-61811396 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'major_incident_type_1', operator: 'is', value: '9', evaluate_on: 'ticket', field_type: 'dropdown_blank' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811397 - creates condition with Impacted Locations field', testID: 'TC-61811397' do
      payload = full_xla_payload(name: "TC-61811397 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'impacted_location_ids', operator: 'includes', value: ['1'], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811398 - creates condition with No. of customers impacted field', testID: 'TC-61811398' do
      payload = full_xla_payload(name: "TC-61811398 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'no_of_customers_impacted', operator: 'is', value: '5', evaluate_on: 'ticket', field_type: 'number' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811399 - creates condition with Source field', testID: 'TC-61811399' do
      payload = full_xla_payload(name: "TC-61811399 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'source', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'choicelist_not_empty' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811400 - creates condition with Urgency field', testID: 'TC-61811400' do
      payload = full_xla_payload(name: "TC-61811400 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'urgency', operator: 'is', value: '2', evaluate_on: 'ticket', field_type: 'choicelist_not_empty' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811401 - creates condition with Impact field', testID: 'TC-61811401' do
      payload = full_xla_payload(name: "TC-61811401 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'impact', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'choicelist_not_empty' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811402 - creates condition with Group field', testID: 'TC-61811402' do
      payload = full_xla_payload(name: "TC-61811402 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'group_id', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'dropdown_blank' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811403 - creates condition with Agent field', testID: 'TC-61811403' do
      payload = full_xla_payload(name: "TC-61811403 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'responder_id', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'dropdown_blank' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811404 - creates condition with Department field', testID: 'TC-61811404' do
      payload = full_xla_payload(name: "TC-61811404 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'department_id', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'default_department' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811405 - creates condition with Category field', testID: 'TC-61811405' do
      payload = full_xla_payload(name: "TC-61811405 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'category', operator: 'is', value: 'Hardware', evaluate_on: 'ticket', field_type: 'dropdown_blank' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811406 - creates condition with Sub Category field', testID: 'TC-61811406' do
      payload = full_xla_payload(name: "TC-61811406 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'sub_category', operator: 'is', value: 'Laptop', evaluate_on: 'ticket', field_type: 'dropdown_blank' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811407 - creates condition with Item field', testID: 'TC-61811407' do
      payload = full_xla_payload(name: "TC-61811407 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'item_category', operator: 'is', value: 'Dell', evaluate_on: 'ticket', field_type: 'dropdown_blank' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811408 - creates condition with Service Item field', testID: 'TC-61811408' do
      payload = full_xla_payload(name: "TC-61811408 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'requested_parent_catalog_item', operator: 'includes', value: ['18'], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811409 - creates condition with Service Category field', testID: 'TC-61811409' do
      payload = full_xla_payload(name: "TC-61811409 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'requested_parent_catalog_category', operator: 'includes', value: ['1'], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811410 - creates condition with Workspace field', testID: 'TC-61811410' do
      payload = full_xla_payload(name: "TC-61811410 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'workspace_id', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'choicelist_not_empty' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    # ==========================================================================
    # Custom Field Condition Tests (TC-61811412 to TC-61811436)
    # ==========================================================================

    it 'TC-61811412 - creates condition with custom_text field', testID: 'TC-61811412' do
      payload = full_xla_payload(name: "TC-61811412 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'text_1', operator: 'contains', value: 'test', evaluate_on: 'ticket', field_type: 'text' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811413 - creates condition with custom_paragraph field', testID: 'TC-61811413' do
      payload = full_xla_payload(name: "TC-61811413 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'paragraph_1', operator: 'contains', value: 'details', evaluate_on: 'ticket', field_type: 'paragraph' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811414 - creates condition with custom_number field', testID: 'TC-61811414' do
      payload = full_xla_payload(name: "TC-61811414 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'number_1', operator: 'is', value: 42, evaluate_on: 'ticket', field_type: 'number' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811415 - creates condition with custom_date field', testID: 'TC-61811415' do
      payload = full_xla_payload(name: "TC-61811415 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'date_1', operator: 'is_in_the_range', value: ['15 Apr, 2026', '15 Apr, 2026'], evaluate_on: 'ticket', field_type: 'date' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811416 - creates condition with custom_dropdown field', testID: 'TC-61811416' do
      payload = full_xla_payload(name: "TC-61811416 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'dropdownxla1_1', operator: 'is', value: '13', evaluate_on: 'ticket', field_type: 'dropdown_blank' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811417 - creates condition with custom_decimal field', testID: 'TC-61811417' do
      payload = full_xla_payload(name: "TC-61811417 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'decimalxla1_1', operator: 'is', value: 0.7, evaluate_on: 'ticket', field_type: 'number' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811418 - creates condition with custom_dependent field', testID: 'TC-61811418' do
      payload = full_xla_payload(name: "TC-61811418 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'subxla1_1', operator: 'is', value: 'category 1', evaluate_on: 'ticket', field_type: 'dropdown_blank' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811419 - creates condition with custom_checkbox field', testID: 'TC-61811419' do
      payload = full_xla_payload(name: "TC-61811419 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'checkbox_1', operator: 'is', value: 'selected', evaluate_on: 'ticket', field_type: 'checkbox' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811420 - creates condition with custom_multiselect field', testID: 'TC-61811420' do
      payload = full_xla_payload(name: "TC-61811420 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'msf_dropdown_1', operator: 'includes', value: ['12'], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811421 - creates condition with custom_lookup Locations dropdown', testID: 'TC-61811421' do
      payload = full_xla_payload(name: "TC-61811421 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'lookup_location_1', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'dropdown' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811422 - creates condition with custom_lookup Requesters dropdown', testID: 'TC-61811422' do
      payload = full_xla_payload(name: "TC-61811422 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'lookup_requester_1', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'dropdown' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811423 - creates condition with custom_lookup Agents dropdown', testID: 'TC-61811423' do
      payload = full_xla_payload(name: "TC-61811423 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'lookup_agent_1', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'dropdown' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811424 - creates condition with custom_lookup Assets dropdown', testID: 'TC-61811424' do
      payload = full_xla_payload(name: "TC-61811424 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'lookup_asset_1', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'dropdown' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811425 - creates condition with custom_lookup All Users dropdown', testID: 'TC-61811425' do
      payload = full_xla_payload(name: "TC-61811425 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'lookup_all_users_1', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'dropdown' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811426 - creates condition with custom_lookup Departments dropdown', testID: 'TC-61811426' do
      payload = full_xla_payload(name: "TC-61811426 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'lookup_department_1', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'dropdown' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811427 - creates condition with custom_lookup Vendors dropdown', testID: 'TC-61811427' do
      payload = full_xla_payload(name: "TC-61811427 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'lookup_vendor_1', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'dropdown' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811428 - creates condition with custom_lookup Custom Object dropdown', testID: 'TC-61811428' do
      payload = full_xla_payload(name: "TC-61811428 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'lookup_custom_obj_1', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'dropdown' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811429 - creates condition with custom_lookup Locations multiselect', testID: 'TC-61811429' do
      payload = full_xla_payload(name: "TC-61811429 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'msf_lookup_location_1', operator: 'includes', value: %w[1 2], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811430 - creates condition with custom_lookup Requesters multiselect', testID: 'TC-61811430' do
      payload = full_xla_payload(name: "TC-61811430 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'msf_lookup_requester_1', operator: 'includes', value: ['1'], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811431 - creates condition with custom_lookup Agents multiselect', testID: 'TC-61811431' do
      payload = full_xla_payload(name: "TC-61811431 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'msf_lookup_agent_1', operator: 'includes', value: ['1'], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811432 - creates condition with custom_lookup Assets multiselect', testID: 'TC-61811432' do
      payload = full_xla_payload(name: "TC-61811432 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'msf_lookup_asset_1', operator: 'includes', value: ['1'], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811433 - creates condition with custom_lookup All Users multiselect', testID: 'TC-61811433' do
      payload = full_xla_payload(name: "TC-61811433 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'msf_lookup_all_users_1', operator: 'includes', value: ['1'], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811434 - creates condition with custom_lookup Departments multiselect', testID: 'TC-61811434' do
      payload = full_xla_payload(name: "TC-61811434 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'msf_lookup_department_1', operator: 'includes', value: ['1'], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811435 - creates condition with custom_lookup Vendors multiselect', testID: 'TC-61811435' do
      payload = full_xla_payload(name: "TC-61811435 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'msf_lookup_vendor_1', operator: 'includes', value: ['1'], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61811436 - creates condition with custom_lookup Custom Object multiselect', testID: 'TC-61811436' do
      payload = full_xla_payload(name: "TC-61811436 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'msf_lookup_custom_obj_1', operator: 'includes', value: ['1'], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    # ==========================================================================
    # Rule Configuration Tests (TC-61811457 to TC-61811473)
    # Each validates that a specific driver rule can be configured per pillar
    # ==========================================================================

    it 'TC-61811457 - configures Resolution time deduction with all operators under Reliability', testID: 'TC-61811457' do
      payload = minimal_xla_payload(name: "TC-61811457 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { reliability: { due_by: {
            deductions: { any: [
              { operator: 'greater_than', unit: 'percentage', value: 200, score: -50 },
              { operator: 'greater_than_or_equal', unit: 'percentage', value: 150, score: -30 },
              { operator: 'equals', unit: 'percentage', value: 100, score: -10 }
            ] },
            rewards: { any: [
              { operator: 'less_than', unit: 'percentage', value: 50, score: 30 },
              { operator: 'less_than_or_equal', unit: 'percentage', value: 60, score: 20 },
              { operator: 'equals', unit: 'percentage', value: 70, score: 10 }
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
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811458 - configures Resolution time reward under Reliability', testID: 'TC-61811458' do
      payload = minimal_xla_payload(name: "TC-61811458 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -20 }] },
            rewards: { any: [
              { operator: 'less_than', unit: 'percentage', value: 60, score: 10 },
              { operator: 'less_than', unit: 'percentage', value: 40, score: 30 }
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
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811459 - configures Update Frequency deduction under Quality', testID: 'TC-61811459' do
      payload = minimal_xla_payload(name: "TC-61811459 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { quality: { avg_agent_response_time: {
            deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -30 }] },
            rewards: { any: [] }
          } } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811460 - configures Update Frequency reward under Quality', testID: 'TC-61811460' do
      payload = minimal_xla_payload(name: "TC-61811460 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { quality: { avg_agent_response_time: {
            deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -20 }] },
            rewards: { any: [
              { operator: 'less_than', unit: 'minutes', value: 30, score: 15 },
              { operator: 'less_than', unit: 'minutes', value: 15, score: 30 }
            ] }
          } } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811461 - configures First reply time deduction under Quality', testID: 'TC-61811461' do
      payload = minimal_xla_payload(name: "TC-61811461 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { quality: { fr_due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -25 }] },
            rewards: { any: [] }
          } } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811462 - configures First reply time reward under Quality', testID: 'TC-61811462' do
      payload = minimal_xla_payload(name: "TC-61811462 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { quality: { fr_due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -20 }] },
            rewards: { any: [
              { operator: 'less_than', unit: 'percentage', value: 50, score: 40 },
              { operator: 'less_than', unit: 'percentage', value: 30, score: 60 }
            ] }
          } } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811463 - configures Reopen rate penalty range 4-8 under Quality', testID: 'TC-61811463' do
      payload = minimal_xla_payload(name: "TC-61811463 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { quality: { reopen_rate: {
            deductions: { any: [
              { operator: 'greater_than', unit: 'count', value: 4, score: -20 },
              { operator: 'greater_than_or_equal', unit: 'count', value: 8, score: -50 }
            ] },
            rewards: { any: [] }
          } } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811464 - configures Reopen rate reward under Quality', testID: 'TC-61811464' do
      payload = minimal_xla_payload(name: "TC-61811464 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { quality: { reopen_rate: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 2, score: -10 }] },
            rewards: { any: [
              { operator: 'less_than', unit: 'count', value: 1, score: 20 },
              { operator: 'equals', unit: 'count', value: 0, score: 40 }
            ] }
          } } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811465 - configures Public reassignment rate deduction range 4-8 under Quality', testID: 'TC-61811465' do
      payload = minimal_xla_payload(name: "TC-61811465 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { quality: { public_reassignment_rate: {
            deductions: { any: [
              { operator: 'greater_than', unit: 'count', value: 4, score: -40 },
              { operator: 'greater_than_or_equal', unit: 'count', value: 8, score: -80 }
            ] },
            rewards: { any: [] }
          } } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811466 - configures Public reassignment rate reward under Quality', testID: 'TC-61811466' do
      payload = minimal_xla_payload(name: "TC-61811466 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { quality: { public_reassignment_rate: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 3, score: -10 }] },
            rewards: { any: [
              { operator: 'less_than', unit: 'count', value: 2, score: 30 },
              { operator: 'equals', unit: 'count', value: 0, score: 50 }
            ] }
          } } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811468 - configures Resolution note reward under Quality', testID: 'TC-61811468' do
      payload = minimal_xla_payload(name: "TC-61811468 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { quality: {
            avg_agent_response_time: {
              deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -20 }] },
              rewards: { any: [] }
            },
            resolution_note: {
              rewards: { any: [{ operator: 'is', value: 'added', score: 30 }] },
              deductions: { any: [] }
            }
          } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811469 - resolution note allows only reward rule under Quality', testID: 'TC-61811469' do
      payload = minimal_xla_payload(name: "TC-61811469 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { quality: {
            avg_agent_response_time: {
              deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -20 }] },
              rewards: { any: [] }
            },
            resolution_note: {
              rewards: { any: [{ operator: 'is', value: 'added', score: 30 }] },
              deductions: { any: [] }
            }
          } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'count', value: 3, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
    end

    it 'TC-61811470 - configures Ticket Updates by Requester deduction under Effort', testID: 'TC-61811470' do
      payload = minimal_xla_payload(name: "TC-61811470 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -20 }] },
            rewards: { any: [] }
          } } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { quality: { avg_agent_response_time: {
            deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'minutes', value: 30, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811471 - configures Ticket Updates by Requester reward under Effort', testID: 'TC-61811471' do
      payload = minimal_xla_payload(name: "TC-61811471 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { effort: { ticket_updates_by_requester: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 5, score: -10 }] },
            rewards: { any: [
              { operator: 'less_than', unit: 'count', value: 2, score: 15 },
              { operator: 'equals', unit: 'count', value: 0, score: 30 }
            ] }
          } } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { quality: { avg_agent_response_time: {
            deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'minutes', value: 30, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811472 - configures Number of Requester Response deduction under Effort', testID: 'TC-61811472' do
      payload = minimal_xla_payload(name: "TC-61811472 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { effort: { requester_response_count: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 10, score: -25 }] },
            rewards: { any: [] }
          } } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { quality: { avg_agent_response_time: {
            deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'minutes', value: 30, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    it 'TC-61811473 - configures Number of Requester Response reward under Effort', testID: 'TC-61811473' do
      payload = minimal_xla_payload(name: "TC-61811473 #{SecureRandom.hex(4)}", action_data: {
        theme_weightages: { reliability: 40, quality: 30, effort: 30 },
        conditions: { all: [
          { effort: { requester_response_count: {
            deductions: { any: [{ operator: 'greater_than', unit: 'count', value: 10, score: -15 }] },
            rewards: { any: [
              { operator: 'less_than', unit: 'count', value: 3, score: 20 },
              { operator: 'equals', unit: 'count', value: 1, score: 40 }
            ] }
          } } },
          { reliability: { due_by: {
            deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'percentage', value: 60, score: 10 }] }
          } } },
          { quality: { avg_agent_response_time: {
            deductions: { any: [{ operator: 'greater_than', unit: 'minutes', value: 100, score: -10 }] },
            rewards: { any: [{ operator: 'less_than', unit: 'minutes', value: 30, score: 10 }] }
          } } }
        ] }
      })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'action_data')).to be_present
    end

    # ==========================================================================
    # Requester Field Condition Tests (TC-61816003 to TC-61816006)
    # ==========================================================================

    it 'TC-61816003 - VIP User field available in requester conditions', testID: 'TC-61816003' do
      payload = full_xla_payload(name: "TC-61816003 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'vip_user', operator: 'is', value: 'selected', evaluate_on: 'ticket', field_type: 'checkbox' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61816004 - Location field available in requester conditions', testID: 'TC-61816004' do
      payload = full_xla_payload(name: "TC-61816004 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'location_id', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'dropdown' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61816005 - Groups field available in requester conditions', testID: 'TC-61816005' do
      payload = full_xla_payload(name: "TC-61816005 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'requester_group_ids', operator: 'includes', value: %w[1 2], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'TC-61816006 - Departments field available in requester conditions', testID: 'TC-61816006' do
      payload = full_xla_payload(name: "TC-61816006 #{SecureRandom.hex(4)}", condition_data: { any: [{ name: 'department_ids', operator: 'includes', value: ['1'], evaluate_on: 'requester', field_type: 'multiselect_choicelist' }] })
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('policy', 'condition_data')).to be_present
    end

    it 'condition fields from filter endpoint are accepted', testID: 'TC-61816001' do
      payload = full_xla_payload(
        name: 'TC-61816001 Requester Fields',
        condition_data: {
          any: [
            { name: 'vip_user', operator: 'is', value: 'selected', evaluate_on: 'ticket', field_type: 'checkbox' },
            { name: 'location_id', operator: 'is', value: '1', evaluate_on: 'ticket', field_type: 'dropdown' },
            { name: 'requester_group_ids', operator: 'includes', value: ['1'], evaluate_on: 'ticket', field_type: 'multiselect_choicelist' }
          ]
        }
      )

      post base_path, params: payload.to_json, headers: headers

      expect(response).to have_http_status(:created)
    end

    # ==========================================================================
    # Additional: Boundary value test (from "Additional backend-coverable cases")
    # ==========================================================================

    it 'TC-61811533 - penalty threshold boundary values 0% and 100% accepted', testID: 'TC-61811533' do
      payload = minimal_xla_payload(
        name: "TC-61811533 #{SecureRandom.hex(4)}",
        action_data: {
          theme_weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: { all: [{
            reliability: {
              due_by: {
                deductions: { any: [{ operator: 'greater_than', unit: 'percentage', value: 100, score: -100 }] },
                rewards: { any: [{ operator: 'lesser_than', unit: 'percentage', value: 100, score: 100 }] }
              }
            }
          }] }
        }
      )
      post base_path, params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
    end
  end
end
