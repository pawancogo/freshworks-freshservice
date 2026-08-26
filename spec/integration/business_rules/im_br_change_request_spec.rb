# frozen_string_literal: true

RSpec.describe 'Instance Management - Change Business Rules', type: :request do
  include Integration::Admin::BusinessRulesApiHelper
  include Integration::Admin::ImBrInstanceManagementHelpers
  include Integration::Core::ChangesApiHelper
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
    it 'creates change BR with all condition fields and reads back correctly', testID: '61683454' do
      payload = build_condition_br_payload('change', group_ids, dept_ids, agent_ids)
      restore_test_context

      json = create_change_business_rule(headers: cookie_headers, **payload)
      expect(response).to have_http_status(:ok)
      br_id = json.dig('business_rule', 'id')
      expect(br_id).to be_present

      restore_test_context
      show_json = view_change_business_rule(id: br_id, headers: cookie_headers)
      expect(response).to have_http_status(:ok)

      aggregate_failures 'change condition BR fields' do
        actual_br = show_json['business_rule']
        assert_br_fields(actual_br, payload)
        expect(actual_br['condition_data']['all']).to be_an(Array)
        expect(actual_br['condition_data']['all'].length).to eq(payload[:condition_data]['all'].length)
      end
    end
  end

  describe 'Global workspace - Action fields' do
    it 'creates change BR with all action fields and reads back correctly', testID: '61683455' do
      payload = build_action_br_payload('change', group_ids, dept_ids, agent_ids, location_ids)
      restore_test_context

      json = create_change_business_rule(headers: cookie_headers, **payload)
      expect(response).to have_http_status(:ok)
      br_id = json.dig('business_rule', 'id')
      expect(br_id).to be_present

      restore_test_context
      show_json = view_change_business_rule(id: br_id, headers: cookie_headers)
      expect(response).to have_http_status(:ok)

      aggregate_failures 'change action BR fields' do
        actual_br = show_json['business_rule']
        assert_br_fields(actual_br, payload, skip_keys: %w[condition_data action_data workspace_id])
        expect(actual_br['condition_data']['any']).to be_an(Array)
        expect(actual_br['action_data']['action']).to be_an(Array)
        expect(actual_br['action_data']['action'].length).to eq(payload[:action_data]['action'].length)
      end
    end
  end

  describe 'Local (IT) workspace - Condition fields' do
    it 'creates workspace-scoped change BR with condition fields', testID: '61683456' do
      payload = build_condition_br_payload('change', group_ids, dept_ids, agent_ids)
      restore_test_context
      ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first

      json = create_change_business_rule(headers: cookie_headers, workspace_id: ws.display_id, **payload)
      expect(response).to have_http_status(:ok)
      br_id = json.dig('business_rule', 'id')
      expect(br_id).to be_present

      restore_test_context
      show_json = view_change_business_rule(id: br_id, headers: cookie_headers, workspace_id: ws.display_id)
      expect(response).to have_http_status(:ok)

      aggregate_failures 'ws-scoped change condition fields' do
        actual_br = show_json['business_rule']
        assert_br_fields(actual_br, payload)
        expect(actual_br['condition_data']['all'].length).to eq(payload[:condition_data]['all'].length)
      end
    end
  end

  describe 'Local (IT) workspace - Action fields' do
    it 'creates workspace-scoped change BR with action fields', testID: '61683457' do
      payload = build_action_br_payload('change', group_ids, dept_ids, agent_ids, location_ids)
      restore_test_context
      ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first

      json = create_change_business_rule(headers: cookie_headers, workspace_id: ws.display_id, **payload)
      expect(response).to have_http_status(:ok)
      br_id = json.dig('business_rule', 'id')
      expect(br_id).to be_present

      restore_test_context
      show_json = view_change_business_rule(id: br_id, headers: cookie_headers, workspace_id: ws.display_id)
      expect(response).to have_http_status(:ok)

      aggregate_failures 'ws-scoped change action fields' do
        actual_br = show_json['business_rule']
        assert_br_fields(actual_br, payload, skip_keys: %w[condition_data action_data workspace_id])
        expect(actual_br['action_data']['action'].length).to eq(payload[:action_data]['action'].length)
      end
    end
  end

  describe 'Execution' do
    it 'validates change against active business rule', testID: '61683459' do
      br_payload = build_validation_br_payload('change')
      restore_test_context

      br_json = create_change_business_rule(headers: cookie_headers, **br_payload)
      expect(response).to have_http_status(:ok)
      expect(br_json.dig('business_rule', 'id')).to be_present

      restore_test_context
      ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first
      change_payload = {
        subject: 'business rule exec check',
        requester_id: admin_user.id,
        description: '<div>Test change</div>',
        planned_start_date: Time.zone.now.iso8601,
        planned_end_date: (Time.zone.now + 2400).iso8601,
        priority: 2,
        change_type: 4,
        impact: 2,
        risk: 3,
        workspace_id: ws.display_id
      }

      create_change(headers: v2_headers, **change_payload)

      aggregate_failures 'change BR validation error' do
        json = parse_response_body
        errors = json['errors']
        expect(errors).to be_present
        error = errors.find { |e| e['field']&.include?('business_rules') || e['message']&.include?('Business Rules') }
        expect(error).to be_present, "Expected BR validation error, got: #{errors.inspect}"
      end
    end
  end

  describe 'Edit' do
    it 'updates change business rule conditions and actions', testID: '61683461' do
      original_payload = build_action_br_payload('change', group_ids, dept_ids, agent_ids, location_ids)
      restore_test_context

      create_json = create_change_business_rule(headers: cookie_headers, **original_payload)
      expect(response).to have_http_status(:ok)
      br_id = create_json.dig('business_rule', 'id')

      updated_attrs = {
        name: "change BR2_edited_#{SecureRandom.hex(4)}",
        description: 'Edited business rules with all fields in action',
        user_type: 'agent',
        form_type: 'new_form',
        rule_type: 'client_side',
        module_type: 'change',
        is_reversible: true,
        is_validation: false,
        state: 'active',
        condition_data: {
          'all' => [
            { 'name' => 'first_name', 'value' => 'FN',
              'operator' => 'does_not_contain', 'evaluate_on' => 'current_user' },
            { 'name' => 'last_name', 'value' => 'LN',
              'operator' => 'ends_with', 'evaluate_on' => 'current_user' },
            { 'name' => 'job_title', 'value' => 'Design',
              'operator' => 'contains', 'evaluate_on' => 'current_user' },
            { 'name' => 'phone', 'operator' => 'is_empty', 'evaluate_on' => 'current_user' }
          ]
        },
        action_data: {
          'action' => [
            { 'name' => %w[status impact priority group_id department_id category attachment_ids config_item_ids],
              'property' => 'hide', 'execute_on' => { 'group_id' => %w[default move] } }
          ]
        }
      }

      restore_test_context
      update_change_business_rule(id: br_id, headers: cookie_headers, **updated_attrs)
      expect(response).to have_http_status(:ok)

      restore_test_context
      show_json = view_change_business_rule(id: br_id, headers: cookie_headers)
      expect(response).to have_http_status(:ok)

      aggregate_failures 'updated change BR' do
        actual_br = show_json['business_rule']
        expect(actual_br['name']).to eq(updated_attrs[:name])
        expect(actual_br['description']).to eq(updated_attrs[:description])
        expect(actual_br['condition_data']['all']).to be_an(Array)
        expect(actual_br['condition_data']['all'].length).to eq(4)
        expect(actual_br['action_data']['action'].first['property']).to eq('hide')
      end
    end
  end

  describe 'Delete' do
    it 'deletes change business rule', testID: '61683463' do
      payload = build_simple_br_payload('change')
      restore_test_context

      create_json = create_change_business_rule(headers: cookie_headers, **payload)
      expect(response).to have_http_status(:ok)
      br_id = create_json.dig('business_rule', 'id')
      br_name = create_json.dig('business_rule', 'name')

      restore_test_context
      delete_change_business_rule(id: br_id, headers: cookie_headers)
      expect(response).to have_http_status(:no_content).or have_http_status(:ok)

      restore_test_context
      list_json = list_change_business_rules(headers: cookie_headers)
      rules = Array(list_json['business_rule'])
      matching = rules.select { |r| r['name'] == br_name }
      expect(matching).to be_empty, 'Change BR was not deleted'
    end
  end
end
