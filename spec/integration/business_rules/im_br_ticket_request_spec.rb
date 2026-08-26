# frozen_string_literal: true

RSpec.describe 'Instance Management - Ticket Business Rules', type: :request do
  include Integration::Admin::BusinessRulesApiHelper
  include Integration::Admin::ImBrInstanceManagementHelpers
  include Integration::Core::TicketApiHelper
  include Integration::Cmdb::LocationApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::DepartmentApiHelper
  include Integration::WorkspaceApiHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  let(:cookie_headers) do
    {
      'Accept' => 'application/json',
      'Content-Type' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  let(:v2_headers) do
    {
      'Accept' => 'application/json',
      'Content-Type' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:group_ids) { setup_groups }
  let(:dept_ids) { setup_departments }
  let(:agent_ids) { setup_agents(group_ids: group_ids) }
  let(:location_ids) { setup_locations }

  before do
    restore_test_context
    enable_feature(:business_rules)
    enable_feature(:itil_modules)
  end

  after do
    restore_test_context
    disable_feature(:business_rules) if Account.current&.features_included?(:business_rules)
    disable_feature(:itil_modules) if Account.current&.features_included?(:itil_modules)
  end

  describe 'Global workspace - Condition fields' do
    it 'creates ticket BR with all condition fields and reads back correctly', testID: '61683450' do
      payload = build_condition_br_payload('ticket', group_ids, dept_ids, agent_ids)
      restore_test_context

      json = create_ticket_business_rule(headers: cookie_headers, **payload)
      expect(response).to have_http_status(:ok)
      br_id = json.dig('business_rule', 'id')
      expect(br_id).to be_present

      restore_test_context
      show_json = view_ticket_business_rule(id: br_id, headers: cookie_headers)
      expect(response).to have_http_status(:ok)

      aggregate_failures 'condition BR fields' do
        actual_br = show_json['business_rule']
        assert_br_fields(actual_br, payload)
        expect(actual_br['condition_data']).to be_present
        expect(actual_br['condition_data']['all']).to be_an(Array)
        expect(actual_br['condition_data']['all'].length).to eq(payload[:condition_data]['all'].length)
      end
    end
  end

  describe 'Global workspace - Action fields' do
    it 'creates ticket BR with all action fields and reads back correctly', testID: '61683451' do
      payload = build_action_br_payload('ticket', group_ids, dept_ids, agent_ids, location_ids)
      restore_test_context

      json = create_ticket_business_rule(headers: cookie_headers, **payload)
      expect(response).to have_http_status(:ok)
      br_id = json.dig('business_rule', 'id')
      expect(br_id).to be_present

      restore_test_context
      show_json = view_ticket_business_rule(id: br_id, headers: cookie_headers)
      expect(response).to have_http_status(:ok)

      aggregate_failures 'action BR fields' do
        actual_br = show_json['business_rule']
        assert_br_fields(actual_br, payload, skip_keys: %w[condition_data action_data workspace_id])
        expect(actual_br['condition_data']).to be_present
        expect(actual_br['condition_data']['any']).to be_an(Array)
        expect(actual_br['action_data']).to be_present
        expect(actual_br['action_data']['action']).to be_an(Array)
        expect(actual_br['action_data']['action'].length).to eq(payload[:action_data]['action'].length)
      end
    end
  end

  describe 'Local (IT) workspace - Condition fields' do
    it 'creates workspace-scoped ticket BR with condition fields', testID: '61683452' do
      payload = build_condition_br_payload('ticket', group_ids, dept_ids, agent_ids)
      restore_test_context
      ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first

      json = create_ticket_business_rule(headers: cookie_headers, workspace_id: ws.display_id, **payload)
      expect(response).to have_http_status(:ok)
      br_id = json.dig('business_rule', 'id')
      expect(br_id).to be_present

      restore_test_context
      show_json = view_ticket_business_rule(id: br_id, headers: cookie_headers, workspace_id: ws.display_id)
      expect(response).to have_http_status(:ok)

      aggregate_failures 'ws-scoped condition fields' do
        actual_br = show_json['business_rule']
        assert_br_fields(actual_br, payload)
        expect(actual_br['condition_data']['all'].length).to eq(payload[:condition_data]['all'].length)
      end
    end
  end

  describe 'Local (IT) workspace - Action fields' do
    it 'creates workspace-scoped ticket BR with action fields', testID: '61683453' do
      payload = build_action_br_payload('ticket', group_ids, dept_ids, agent_ids, location_ids)
      restore_test_context
      ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first

      json = create_ticket_business_rule(headers: cookie_headers, workspace_id: ws.display_id, **payload)
      expect(response).to have_http_status(:ok)
      br_id = json.dig('business_rule', 'id')
      expect(br_id).to be_present

      restore_test_context
      show_json = view_ticket_business_rule(id: br_id, headers: cookie_headers, workspace_id: ws.display_id)
      expect(response).to have_http_status(:ok)

      aggregate_failures 'ws-scoped action fields' do
        actual_br = show_json['business_rule']
        assert_br_fields(actual_br, payload, skip_keys: %w[condition_data action_data workspace_id])
        expect(actual_br['action_data']['action'].length).to eq(payload[:action_data]['action'].length)
      end
    end
  end

  describe 'Execution' do
    it 'validates ticket against active business rule', testID: '61683458' do
      br_payload = build_validation_br_payload('ticket')
      restore_test_context

      br_json = create_ticket_business_rule(headers: cookie_headers, **br_payload)
      expect(response).to have_http_status(:ok)
      expect(br_json.dig('business_rule', 'id')).to be_present

      restore_test_context
      ticket_payload = {
        email: admin_user.email,
        description: 'Biz rule execution check',
        subject: 'Ticket for global rule business exec check',
        status: 3,
        priority: 2,
        source: 2,
        urgency: 2,
        impact: 2
      }

      create_ticket(headers: v2_headers, **ticket_payload)

      aggregate_failures 'BR validation error' do
        json = parse_response_body
        errors = json['errors']
        expect(errors).to be_present
        error = errors.find { |e| e['message']&.include?('Validation message edited') }
        expect(error).to be_present, "Expected BR validation error, got: #{errors.inspect}"
      end
    end
  end

  describe 'Edit' do
    it 'updates ticket business rule conditions and actions', testID: '61683460' do
      original_payload = build_condition_br_payload('ticket', group_ids, dept_ids, agent_ids)
      restore_test_context

      create_json = create_ticket_business_rule(headers: cookie_headers, **original_payload)
      expect(response).to have_http_status(:ok)
      br_id = create_json.dig('business_rule', 'id')

      updated_attrs = {
        name: "ticket BR1_edited_#{SecureRandom.hex(4)}",
        description: 'edited Business rules with all fields in condition',
        user_type: 'both',
        form_type: 'both',
        rule_type: 'client_side',
        module_type: 'ticket',
        is_reversible: true,
        is_validation: true,
        state: 'active',
        condition_data: {
          'any' => [
            { 'name' => 'subject', 'value' => 'edited global rule',
              'operator' => 'does_not_contain', 'evaluate_on' => 'ticket' },
            { 'name' => 'status', 'value' => %w[2 3],
              'operator' => 'includes', 'evaluate_on' => 'ticket' },
            { 'name' => 'impact', 'value' => '2',
              'operator' => 'is_not', 'evaluate_on' => 'ticket' },
            { 'name' => 'priority', 'operator' => 'is_empty', 'evaluate_on' => 'ticket' }
          ]
        },
        action_data: {
          'action' => [{ 'name' => ['New Validation message'], 'property' => 'message' }]
        }
      }

      restore_test_context
      update_ticket_business_rule(id: br_id, headers: cookie_headers, **updated_attrs)
      expect(response).to have_http_status(:ok)

      restore_test_context
      show_json = view_ticket_business_rule(id: br_id, headers: cookie_headers)
      expect(response).to have_http_status(:ok)

      aggregate_failures 'updated ticket BR' do
        actual_br = show_json['business_rule']
        expect(actual_br['name']).to eq(updated_attrs[:name])
        expect(actual_br['description']).to eq(updated_attrs[:description])
        expect(actual_br['condition_data']['any']).to be_an(Array)
        expect(actual_br['condition_data']['any'].length).to eq(4)
      end
    end
  end

  describe 'Delete' do
    it 'deletes ticket business rule', testID: '61683462' do
      payload = build_simple_br_payload('ticket')
      restore_test_context

      create_json = create_ticket_business_rule(headers: cookie_headers, **payload)
      expect(response).to have_http_status(:ok)
      br_id = create_json.dig('business_rule', 'id')
      br_name = create_json.dig('business_rule', 'name')

      restore_test_context
      delete_ticket_business_rule(id: br_id, headers: cookie_headers)
      expect(response).to have_http_status(:no_content).or have_http_status(:ok)

      restore_test_context
      list_json = list_ticket_business_rules(headers: cookie_headers)
      rules = Array(list_json['business_rule'])
      matching = rules.select { |r| r['name'] == br_name }
      expect(matching).to be_empty, 'Ticket BR was not deleted'
    end
  end
end
