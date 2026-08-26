# frozen_string_literal: true

# Converted from:
# freshservice_automation_Integ/spec/ESM/api_private/dashboards/announcements/
#   announcements_private_api_spec.rb

# Ensures Integration::* API helpers load when this file is run without
# `--tag type:request` (spec_helper_selector would otherwise load spec_helper only).
require_relative '../../integration_spec_helper'

RSpec.describe 'Announcements Private API', type: :request do
  include Integration::Announcements::AnnouncementsApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::RequesterApiHelper
  include Integration::UserManagement::RequesterGroupApiHelper
  include Integration::UserManagement::DepartmentApiHelper

  before_all do
    @account = make_account_current
    ensure_department_form_exists(@account)
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    { 'HTTP_COOKIE' => generate_cookie(admin_user) }
  end

  # Resolve User from agent API response (agent 'id' is the user id)
  def user_for_agent(agent_hash)
    @account.make_current
    User.find(agent_hash['id'])
  end

  # ════════════════════════════════════════════════════════════════
  #  Announcements Create Private API
  # ════════════════════════════════════════════════════════════════
  describe 'Announcements Create Private API' do
    include ActiveSupport::Testing::TimeHelpers

    # Deterministic scheduled vs active boundaries and ISO8601 offsets independent of suite order.
    around do |example|
      travel_to Time.zone.local(2026, 6, 15, 12, 0, 0) do
        example.run
      end
    end

    let(:agent1_headers) { headers }
    let(:agent2) { create_agent!(headers: headers) }

    let(:agent_group1_id) do
      create_agent_group!(
        headers: headers,
        name: "ag1_#{SecureRandom.hex(4)}",
        agent_ids: [admin_user.id]
      )['id']
    end

    let(:agent_group2_id) do
      create_agent_group!(
        headers: headers,
        name: "ag2_#{SecureRandom.hex(4)}",
        agent_ids: [agent2['id']]
      )['id']
    end

    let(:requester1) { create_requester!(headers: headers) }
    let(:requester2) { create_requester!(headers: headers) }

    let(:req_group1_id) do
      rg = create_requester_group!(headers: headers, name: "rg1_#{SecureRandom.hex(4)}")
      add_requester_to_group(id: rg['id'], requester_id: requester1['id'], headers: headers)
      rg['id']
    end

    let(:req_group2_id) do
      rg = create_requester_group!(headers: headers, name: "rg2_#{SecureRandom.hex(4)}")
      add_requester_to_group(id: rg['id'], requester_id: requester2['id'], headers: headers)
      rg['id']
    end

    let(:department1_id) do
      ensure_department_id("dept1_#{SecureRandom.hex(4)}", headers: headers)
    end

    let(:department2_id) do
      ensure_department_id("dept2_#{SecureRandom.hex(4)}", headers: headers)
    end

    let(:restricted_agent1) do
      role_data = create_role(
        name: "ann_role_#{SecureRandom.hex(4)}",
        role_type: 2,
        privileges: %w[manage_tickets reply_ticket edit_note_own create_announcements],
        headers: headers
      )
      role_id = role_data.dig('role', 'id')
      create_agent!(headers: headers, roles: [{ 'role_id' => role_id, 'assignment_scope' => 'assigned_items' }])
    end

    let(:restricted_agent1_headers) do
      { 'HTTP_COOKIE' => generate_cookie(user_for_agent(restricted_agent1)) }
    end

    let(:restricted_agent2) do
      role_data = create_role(
        name: "no_ann_role_#{SecureRandom.hex(4)}",
        role_type: 2,
        privileges: %w[manage_tickets reply_ticket edit_note_own],
        headers: headers
      )
      role_id = role_data.dig('role', 'id')
      create_agent!(headers: headers, roles: [{ 'role_id' => role_id, 'assignment_scope' => 'assigned_items' }])
    end

    let(:restricted_agent2_headers) do
      { 'HTTP_COOKIE' => generate_cookie(user_for_agent(restricted_agent2)) }
    end

    # ── Create with mandatory fields, visibility everyone ──
    it 'creates with mandatory fields and visibility everyone', testID: '61657658' do
      visible_from = (Time.current + 1.hour).iso8601
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'everyone',
        visible_from: visible_from,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['id']).not_to be_nil
      expect(ann['visibility']).to eq('everyone')
      expect(ann['state']).to eq('scheduled')
      expect(ann['is_read']).to be_truthy
      expect(ann['send_email']).to be_falsey
      expect(ann['visible_in_portal']).to be_truthy
    end

    it 'returns scheduled announcement fields on create', testID: '61657659' do
      visible_from = (Time.current + 1.hour).iso8601
      title = "Ann #{SecureRandom.hex(4)}"
      create_announcement(
        title: title,
        body_html: '<p>Testing1</p>',
        visibility: 'everyone',
        visible_from: visible_from,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['title']).to eq(title)
      expect(ann['body_html']).to eq('<p>Testing1</p>')
      expect(ann['visible_till']).to be_nil
      expect(ann['created_by_id']).to eq(admin_user.id)
    end

    it 'verifies created announcement via GET', testID: '61657660' do
      id = create_base_announcement(headers: agent1_headers)
      get_resp = view_announcement(id: id, headers: agent1_headers)
      expect(response).to have_http_status(:ok)
      expect(get_resp.dig('announcement', 'id')).to eq(id)
      expect(get_resp.dig('announcement', 'is_read')).to be_falsey
    end

    # ── Create email-only for requesters_only with time range ──
    it 'creates email-only announcement for requesters', testID: '61657661' do
      visible_from = (Time.current + 1.hour).iso8601
      visible_till = (Time.current + 1.day).iso8601
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'requesters_only',
        visible_from: visible_from,
        visible_till: visible_till,
        send_email: true,
        additional_emails: ['test@test.com'],
        visible_in_portal: false,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['id']).not_to be_nil
      expect(ann['visibility']).to eq('requesters_only')
      expect(ann['send_email']).to be_truthy
    end

    it 'returns body and created_by on email-only create', testID: '61657662' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'requesters_only',
        visible_from: (Time.current + 1.hour).iso8601,
        visible_till: (Time.current + 1.day).iso8601,
        send_email: true,
        additional_emails: ['test@test.com'],
        visible_in_portal: false,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['body_html']).to eq('<p>Testing1</p>')
      expect(ann['is_read']).to be_truthy
      expect(ann['created_by_id']).to eq(admin_user.id)
    end

    it 'returns time range and portal flag on create', testID: '61657663' do
      visible_from = (Time.current + 1.hour).iso8601
      visible_till = (Time.current + 1.day).iso8601
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'requesters_only',
        visible_from: visible_from,
        visible_till: visible_till,
        send_email: true,
        visible_in_portal: false,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['visible_till']).not_to be_nil
      expect(ann['visible_in_portal']).to be_falsey
    end

    it 'returns additional_emails on create', testID: '61657664' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'requesters_only',
        visible_from: (Time.current + 1.hour).iso8601,
        send_email: true,
        additional_emails: ['test@test.com'],
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['additional_emails']).to eq(['test@test.com'])
    end

    it 'verifies email-only announcement via GET', testID: '61657665' do
      id = create_base_announcement(
        visibility: 'requesters_only',
        extra: {
          'send_email' => true,
          'additional_emails' => ['test@test.com'],
          'visible_in_portal' => false,
          'visible_till' => (Time.current + 1.day).iso8601
        },
        headers: agent1_headers
      )
      get_resp = view_announcement(id: id, headers: agent1_headers)
      expect(response).to have_http_status(:ok)
      ann = get_resp['announcement']
      expect(ann['send_email']).to be_truthy
      expect(ann['additional_emails']).to eq(['test@test.com'])
    end

    it 'verifies email-only GET returns body and created_by', testID: '61657666' do
      id = create_base_announcement(
        visibility: 'requesters_only',
        extra: {
          'send_email' => true,
          'body_html' => '<p>EmailOnly</p>'
        },
        headers: agent1_headers
      )
      view_announcement(id: id, headers: agent1_headers)
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['body_html']).to eq('<p>EmailOnly</p>')
      expect(ann['is_read']).to be_falsey
      expect(ann['created_by_id']).to eq(admin_user.id)
    end

    # ── Create agents_only ──
    it 'creates agents_only with portal visibility', testID: '61657667' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'agents_only',
        visible_from: (Time.current + 1.hour).iso8601,
        visible_till: (Time.current + 1.day).iso8601,
        visible_in_portal: true,
        send_email: false,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['visibility']).to eq('agents_only')
      expect(ann['send_email']).to be_falsey
      expect(ann['visible_in_portal']).to be_truthy
    end

    it 'returns scheduled state on agents_only create', testID: '61657668' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>AgentsOnlyBody</p>',
        visibility: 'agents_only',
        visible_from: (Time.current + 1.hour).iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['body_html']).to eq('<p>AgentsOnlyBody</p>')
      expect(ann['state']).to eq('scheduled')
      expect(ann['created_by_id']).to eq(admin_user.id)
    end

    it 'returns created_by_id on agents_only create', testID: '61657669' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'agents_only',
        visible_from: (Time.current + 1.hour).iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('announcement', 'created_by_id')).to eq(admin_user.id)
    end

    it 'verifies agents_only announcement via GET', testID: '61657670' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'agents_only',
        visible_from: (Time.current + 1.hour).iso8601,
        visible_till: (Time.current + 1.day).iso8601,
        visible_in_portal: true,
        headers: agent1_headers
      )
      id = parsed_response.dig('announcement', 'id')
      get_resp = view_announcement(id: id, headers: agent1_headers)
      expect(response).to have_http_status(:ok)
      expect(get_resp.dig('announcement', 'visibility')).to eq('agents_only')
    end

    it 'verifies agents_only GET returns body and state', testID: '61657671' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>AgentsGet</p>',
        visibility: 'agents_only',
        visible_from: (Time.current + 1.hour).iso8601,
        headers: agent1_headers
      )
      id = parsed_response.dig('announcement', 'id')
      view_announcement(id: id, headers: agent1_headers)
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['body_html']).to eq('<p>AgentsGet</p>')
      expect(ann['state']).to eq('scheduled')
    end

    it 'verifies agents_only GET returns created_by_id', testID: '61657672' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'agents_only',
        visible_from: (Time.current + 1.hour).iso8601,
        headers: agent1_headers
      )
      id = parsed_response.dig('announcement', 'id')
      ann = view_announcement(id: id, headers: agent1_headers)['announcement']
      expect(ann['created_by_id']).to eq(admin_user.id)
    end

    # ── Create grouped visibility ──
    it 'creates with grouped visibility', testID: '61657673' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'grouped_visibility',
        visible_from: (Time.current - 1.second).iso8601,
        grouped_visibility_options: 'all_agents',
        agent_groups: [agent_group1_id, agent_group2_id],
        groups: [req_group1_id, req_group2_id],
        departments: [department1_id, department2_id],
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['visibility']).to eq('grouped_visibility')
      expect(ann['state']).to eq('active')
      expect(ann['agent_group_ids']).to include(agent_group1_id, agent_group2_id)
      expect(ann['group_ids']).to include(req_group1_id, req_group2_id)
      expect(ann['department_ids']).to include(department1_id, department2_id)
    end

    it 'returns grouped visibility options on create', testID: '61657674' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'grouped_visibility',
        visible_from: (Time.current - 1.second).iso8601,
        grouped_visibility_options: 'all_agents',
        agent_groups: [agent_group1_id],
        groups: [req_group1_id],
        departments: [department1_id],
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['grouped_visibility_options']).to eq('all_agents')
      expect(ann['state']).to eq('active')
      expect(ann['created_by_id']).to eq(admin_user.id)
    end

    it 'verifies grouped visibility announcement via GET', testID: '61657675' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'grouped_visibility',
        visible_from: (Time.current - 1.second).iso8601,
        grouped_visibility_options: 'all_agents',
        agent_groups: [agent_group1_id, agent_group2_id],
        groups: [req_group1_id, req_group2_id],
        departments: [department1_id, department2_id],
        headers: agent1_headers
      )
      id = parsed_response.dig('announcement', 'id')
      ann = view_announcement(id: id, headers: agent1_headers)['announcement']
      expect(ann['visibility']).to eq('grouped_visibility')
      expect(ann['agent_group_ids']).to include(agent_group1_id, agent_group2_id)
      expect(ann['group_ids']).to include(req_group1_id, req_group2_id)
      expect(ann['department_ids']).to include(department1_id, department2_id)
    end

    # ── Validation: missing mandatory fields ──
    it 'rejects create when mandatory fields missing', testID: '61657677' do
      post '/api/_/announcements', params: {}.to_json,
                                   headers: { 'Content-Type' => 'application/json' }.merge(agent1_headers)
      expect(response).to have_http_status(:bad_request)
      errors = parsed_response['errors']
      aggregate_failures do
        fields = errors.map { |e| e['field'] }
        expect(fields).to include('title')
      end
    end

    it 'rejects title with more than 255 characters', testID: '61657676' do
      create_announcement(
        title: 'a' * 256,
        body_html: '<p>Testing1</p>',
        visibility: 'everyone',
        visible_from: Time.current.iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      errors = parsed_response['errors']
      expect(errors[0]['field']).to eq('title')
    end

    it 'rejects empty spaces in title', testID: '61657678' do
      create_announcement(
        title: '     ',
        body_html: '    ',
        visibility: 'everyone',
        visible_from: Time.current.iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      errors = parsed_response['errors']
      expect(errors[0]['field']).to eq('title')
    end

    it 'rejects invalid visibility value', testID: '61657679' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'every one',
        visible_from: Time.current.iso8601,
        additional_emails: ['invalid_email'],
        send_email: true,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      errors = parsed_response['errors']
      expect(errors[0]['field']).to eq('visibility')
    end

    it 'rejects invalid additional_emails', testID: '61657680' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'everyone',
        visible_from: Time.current.iso8601,
        additional_emails: ['invalid_email'],
        send_email: true,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      errors = parsed_response['errors']
      email_error = errors.find { |e| e['field'] == 'additional_emails' }
      expect(email_error).not_to be_nil
    end

    # ── Validation: date constraints ──
    it 'rejects visible_from with prior date', testID: '61657681' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'everyone',
        visible_from: (Time.current - 1.day).iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('visible_from')
    end

    it 'rejects visible_from greater than visible_till', testID: '61657682' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'everyone',
        visible_from: (Time.current + 1.day).iso8601,
        visible_till: (Time.current - 1.day).iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('visible_till')
    end

    it 'rejects unsupported date format', testID: '61657683' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'everyone',
        visible_from: (Time.current + 1.hour).strftime('%Y-%m-%d'),
        visible_till: (Time.current + 1.day).strftime('%Y-%m-%d'),
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      errors = parsed_response['errors']
      aggregate_failures do
        fields = errors.map { |e| e['field'] }
        expect(fields).to include('visible_from')
      end
    end

    # ── Validation: grouped visibility constraints ──
    it 'rejects grouped_visibility without group/dept ids', testID: '61657684' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'grouped_visibility',
        visible_from: (Time.current + 1.day).iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('groups_or_departments')
    end

    it 'rejects incorrect group/department ids', testID: '61657685' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'grouped_visibility',
        visible_from: (Time.current + 1.day).iso8601,
        agent_groups: [999_999_991],
        groups: [999_999_992],
        departments: [999_999_993],
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      errors = parsed_response['errors']
      aggregate_failures do
        fields = errors.map { |e| e['field'] }
        expect(fields & %w[agent_groups groups departments]).not_to be_empty
      end
    end

    it 'rejects invalid grouped_visibility_options', testID: '61657686' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'grouped_visibility',
        visible_from: (Time.current + 1.day).iso8601,
        agent_groups: [agent_group1_id],
        groups: [req_group1_id],
        departments: [department1_id],
        grouped_visibility_options: 'agents',
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('grouped_visibility_options')
    end

    it 'rejects group/dept ids when visibility is not grouped_visibility', testID: '61657687' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'none',
        visible_from: (Time.current + 1.day).iso8601,
        agent_groups: [agent_group1_id],
        groups: [req_group1_id],
        departments: [department1_id],
        grouped_visibility_options: 'all_agents',
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      errors = parsed_response['errors']
      fields = errors.map { |e| e['field'] }
      aggregate_failures do
        expect(fields).to include('grouped_visibility_options')
      end
    end

    # ── Validation: slack config rejected when slack not integrated ──
    it "rejects slack config with other user's email in send_as", testID: '61657688' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'everyone',
        visible_from: (Time.current + 1.day).iso8601,
        additional_config: {
          'slack' => { 'enabled' => true, 'channel_ids' => [1, 2],
                       'send_as' => agent2['email'] }
        },
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('slack')
    end

    it 'rejects slack config with invalid email format in send_as', testID: '61657689' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'everyone',
        visible_from: (Time.current + 1.day).iso8601,
        additional_config: {
          'slack' => { 'enabled' => true, 'send_as' => 'servicebot', 'workspace_id' => 1 }
        },
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('slack')
    end

    # ── Authorization ──
    it 'denies create without create_announcements privilege', testID: '61657690' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'everyone',
        visible_from: (Time.current + 1.day).iso8601,
        headers: restricted_agent2_headers
      )
      expect(response).to have_http_status(:forbidden)
    end

    # ── email_all_audience ──
    it 'creates with email_all_audience set to true', testID: '61708929' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'everyone',
        visible_from: (Time.current - 1.second).iso8601,
        send_email: true,
        additional_emails: ['test@test.com'],
        visible_in_portal: false,
        additional_config: { 'email_all_audience' => true },
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['send_email']).to be_truthy
      expect(ann['additional_config']['email_all_audience']).to be_truthy
    end

    it 'rejects non-boolean email_all_audience on create', testID: '61708928' do
      create_announcement(
        title: "Ann #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'everyone',
        visible_from: (Time.current - 1.second).iso8601,
        send_email: true,
        additional_config: { 'email_all_audience' => 1234 },
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('email_all_audience')
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  Announcements Get Private API
  # ════════════════════════════════════════════════════════════════
  describe 'Announcements Get Private API' do
    it 'lists all announcements with sideloaded resources', testID: '61657691' do
      ag1 = create_agent_group!(
        headers: headers,
        name: "ag_get1_#{SecureRandom.hex(4)}",
        agent_ids: [admin_user.id]
      )
      rq1 = create_requester!(headers: headers)
      rg1 = create_requester_group!(headers: headers, name: "rg_get1_#{SecureRandom.hex(4)}")
      add_requester_to_group(id: rg1['id'], requester_id: rq1['id'], headers: headers)
      dept1_id = ensure_department_id("dept_get1_#{SecureRandom.hex(4)}", headers: headers)

      create_announcement(
        title: "Ann Get #{SecureRandom.hex(4)}",
        body_html: '<p>Testing1</p>',
        visibility: 'grouped_visibility',
        visible_from: (Time.current - 1.second).iso8601,
        agent_groups: [ag1['id']],
        groups: [rg1['id']],
        departments: [dept1_id],
        grouped_visibility_options: 'all_agents',
        headers: headers
      )
      expect(response).to have_http_status(:ok)

      list_resp = list_announcements(
        include_param: 'user,group,department,agent_group',
        headers: headers
      )
      expect(response).to have_http_status(:ok)
      expect(list_resp['announcements']).to be_an(Array)
      expect(list_resp['announcements'].size).to be >= 1
      expect(list_resp['meta']).to be_present
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  Announcements Update Private API
  # ════════════════════════════════════════════════════════════════
  describe 'Announcements Update Private API' do
    let(:agent1_headers) { headers }
    let(:agent2) { create_agent!(headers: headers) }
    let(:agent2_headers) { { 'HTTP_COOKIE' => generate_cookie(user_for_agent(agent2)) } }

    let(:agent_group1_id) do
      create_agent_group!(
        headers: headers, name: "ag_upd1_#{SecureRandom.hex(4)}",
        agent_ids: [admin_user.id]
      )['id']
    end

    let(:agent_group2_id) do
      create_agent_group!(
        headers: headers, name: "ag_upd2_#{SecureRandom.hex(4)}",
        agent_ids: [agent2['id']]
      )['id']
    end

    let(:req_group1_id) do
      rq = create_requester!(headers: headers)
      rg = create_requester_group!(headers: headers, name: "rg_upd1_#{SecureRandom.hex(4)}")
      add_requester_to_group(id: rg['id'], requester_id: rq['id'], headers: headers)
      rg['id']
    end

    let(:req_group2_id) do
      rq = create_requester!(headers: headers)
      rg = create_requester_group!(headers: headers, name: "rg_upd2_#{SecureRandom.hex(4)}")
      add_requester_to_group(id: rg['id'], requester_id: rq['id'], headers: headers)
      rg['id']
    end

    let(:department1_id) do
      ensure_department_id("dept_upd1_#{SecureRandom.hex(4)}", headers: headers)
    end

    let(:department2_id) do
      ensure_department_id("dept_upd2_#{SecureRandom.hex(4)}", headers: headers)
    end

    let(:restricted_agent1) do
      role_data = create_role(
        name: "ann_upd_role_#{SecureRandom.hex(4)}", role_type: 2,
        privileges: %w[manage_tickets reply_ticket edit_note_own create_announcements],
        headers: headers
      )
      create_agent!(headers: headers,
                    roles: [{ 'role_id' => role_data.dig('role', 'id'),
                              'assignment_scope' => 'assigned_items' }])
    end

    let(:restricted_agent1_headers) do
      { 'HTTP_COOKIE' => generate_cookie(user_for_agent(restricted_agent1)) }
    end

    let(:restricted_agent2) do
      role_data = create_role(
        name: "no_ann_upd_#{SecureRandom.hex(4)}", role_type: 2,
        privileges: %w[manage_tickets reply_ticket edit_note_own],
        headers: headers
      )
      create_agent!(headers: headers,
                    roles: [{ 'role_id' => role_data.dig('role', 'id'),
                              'assignment_scope' => 'assigned_items' }])
    end

    let(:restricted_agent2_headers) do
      { 'HTTP_COOKIE' => generate_cookie(user_for_agent(restricted_agent2)) }
    end

    # ── Update title/description/visibility ──
    it 'updates title, description and visibility to agents_only', testID: '61657692' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        title: "Updated #{SecureRandom.hex(4)}",
        body_html: '<p>Updated Testing1</p>',
        visibility: 'agents_only',
        visible_from: (Time.current + 2.hours).iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['visibility']).to eq('agents_only')
    end

    it 'returns updated body_html on update', testID: '61657693' do
      id = create_base_announcement(headers: agent1_headers)
      new_body = '<p>Updated Testing1</p>'
      update_announcement(id: id, body_html: new_body, headers: agent1_headers)
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('announcement', 'body_html')).to eq(new_body)
    end

    it 'verifies updated announcement via GET', testID: '61657694' do
      id = create_base_announcement(headers: agent1_headers)
      new_title = "Updated #{SecureRandom.hex(4)}"
      update_announcement(id: id, title: new_title, visibility: 'agents_only', headers: agent1_headers)
      ann = view_announcement(id: id, headers: agent1_headers)['announcement']
      expect(ann['title']).to eq(new_title)
      expect(ann['visibility']).to eq('agents_only')
    end

    # ── Update email-only to everyone ──
    it 'updates email-only announcement to everyone', testID: '61657695' do
      id = create_base_announcement(
        visibility: 'none',
        extra: {
          'send_email' => true,
          'additional_emails' => ['test@test.com'],
          'visible_in_portal' => false,
          'visible_till' => (Time.current + 1.day).iso8601
        },
        headers: agent1_headers
      )
      update_announcement(
        id: id,
        visibility: 'everyone',
        send_email: false,
        additional_emails: [],
        visible_in_portal: true,
        visible_from: (Time.current - 1.second).iso8601,
        visible_till: (Time.current + 1.hour).iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['visibility']).to eq('everyone')
      expect(ann['send_email']).to be_falsey
    end

    it 'updates additional_emails to empty array', testID: '61657696' do
      id = create_base_announcement(
        visibility: 'none',
        extra: { 'send_email' => true, 'additional_emails' => ['test@test.com'] },
        headers: agent1_headers
      )
      update_announcement(id: id, additional_emails: [], headers: agent1_headers)
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('announcement', 'additional_emails')).to eq([])
    end

    it 'updates body_html on existing announcement', testID: '61657697' do
      id = create_base_announcement(
        visibility: 'none',
        extra: { 'body_html' => '<p>BeforeUpdate</p>' },
        headers: agent1_headers
      )
      new_body = '<p>AfterUpdate</p>'
      update_announcement(
        id: id,
        body_html: new_body,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['body_html']).to eq(new_body)
      expect(ann['visibility']).to eq('none')
    end

    it 'updates visible_in_portal to true', testID: '61657698' do
      id = create_base_announcement(
        visibility: 'none',
        extra: { 'visible_in_portal' => false },
        headers: agent1_headers
      )
      update_announcement(id: id, visible_in_portal: true, headers: agent1_headers)
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('announcement', 'visible_in_portal')).to be_truthy
    end

    it 'verifies updated email-only via GET - visibility', testID: '61657699' do
      id = create_base_announcement(
        visibility: 'none',
        extra: { 'send_email' => true },
        headers: agent1_headers
      )
      update_announcement(id: id, visibility: 'everyone', send_email: false, headers: agent1_headers)
      ann = view_announcement(id: id, headers: agent1_headers)['announcement']
      expect(ann['visibility']).to eq('everyone')
      expect(ann['send_email']).to be_falsey
    end

    it 'verifies updated email-only via GET - additional_emails', testID: '61657700' do
      id = create_base_announcement(
        visibility: 'none',
        extra: { 'send_email' => true, 'additional_emails' => ['test@test.com'] },
        headers: agent1_headers
      )
      update_announcement(id: id, additional_emails: [], headers: agent1_headers)
      ann = view_announcement(id: id, headers: agent1_headers)['announcement']
      expect(ann['additional_emails']).to eq([])
    end

    it 'verifies updated email-only via GET - title persists', testID: '61657701' do
      id = create_base_announcement(
        visibility: 'none',
        extra: { 'send_email' => true },
        headers: agent1_headers
      )
      new_title = "UpdatedTitle #{SecureRandom.hex(4)}"
      update_announcement(
        id: id,
        title: new_title,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      view_announcement(id: id, headers: agent1_headers)
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['title']).to eq(new_title)
      expect(ann['send_email']).to be_truthy
    end

    it 'verifies updated email-only via GET - state active', testID: '61657702' do
      id = create_base_announcement(
        visibility: 'none',
        extra: {
          'visible_from' => (Time.current + 1.hour).iso8601,
          'visible_till' => (Time.current + 1.day).iso8601
        },
        headers: agent1_headers
      )
      update_announcement(
        id: id,
        visible_from: (Time.current - 1.second).iso8601,
        visible_till: (Time.current + 1.hour).iso8601,
        headers: agent1_headers
      )
      ann = view_announcement(id: id, headers: agent1_headers)['announcement']
      expect(ann['state']).to eq('active')
    end

    # ── Update to grouped visibility ──
    it 'updates to grouped visibility', testID: '61657703' do
      id = create_base_announcement(
        extra: {
          'visible_till' => (Time.current + 1.day).iso8601
        },
        headers: agent1_headers
      )
      update_announcement(
        id: id,
        visibility: 'grouped_visibility',
        agent_groups: [agent_group1_id, agent_group2_id],
        groups: [req_group1_id, req_group2_id],
        departments: [department1_id, department2_id],
        grouped_visibility_options: 'all_agents',
        visible_from: (Time.current + 1.hour).iso8601,
        visible_till: (Time.current + 1.day).iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['visibility']).to eq('grouped_visibility')
      expect(ann['agent_group_ids']).to include(agent_group1_id, agent_group2_id)
      expect(ann['created_by_id']).to eq(admin_user.id)
    end

    it 'returns groups/departments on grouped update', testID: '61657704' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        visibility: 'grouped_visibility',
        agent_groups: [agent_group1_id],
        groups: [req_group1_id, req_group2_id],
        departments: [department1_id, department2_id],
        grouped_visibility_options: 'all_agents',
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['group_ids']).to include(req_group1_id, req_group2_id)
      expect(ann['department_ids']).to include(department1_id, department2_id)
    end

    it 'returns grouped_visibility_options on grouped update', testID: '61657705' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        visibility: 'grouped_visibility',
        agent_groups: [agent_group1_id],
        groups: [req_group1_id],
        departments: [department1_id],
        grouped_visibility_options: 'all_agents',
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['grouped_visibility_options']).to eq('all_agents')
      expect(ann['body_html']).to eq('<p>Testing1</p>')
      expect(ann['created_by_id']).to eq(admin_user.id)
    end

    it 'returns scheduled state on grouped update with future dates', testID: '61657706' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        visibility: 'grouped_visibility',
        agent_groups: [agent_group1_id],
        groups: [req_group1_id],
        departments: [department1_id],
        grouped_visibility_options: 'all_agents',
        visible_from: (Time.current + 1.hour).iso8601,
        visible_till: (Time.current + 1.day).iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('announcement', 'state')).to eq('scheduled')
    end

    it 'verifies grouped update via GET - visibility', testID: '61657707' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        visibility: 'grouped_visibility',
        agent_groups: [agent_group1_id, agent_group2_id],
        groups: [req_group1_id],
        departments: [department1_id],
        grouped_visibility_options: 'all_agents',
        headers: agent1_headers
      )
      ann = view_announcement(id: id, headers: agent1_headers)['announcement']
      expect(ann['visibility']).to eq('grouped_visibility')
      expect(ann['agent_group_ids']).to include(agent_group1_id, agent_group2_id)
    end

    it 'verifies grouped update via GET - grouped_visibility_options', testID: '61657708' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        visibility: 'grouped_visibility',
        agent_groups: [agent_group1_id],
        groups: [req_group1_id],
        departments: [department1_id],
        grouped_visibility_options: 'all_agents',
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      view_announcement(id: id, headers: agent1_headers)
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['grouped_visibility_options']).to eq('all_agents')
      expect(ann['department_ids']).to include(department1_id)
    end

    it 'verifies grouped update via GET - departments', testID: '61657709' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        visibility: 'grouped_visibility',
        agent_groups: [agent_group1_id],
        groups: [req_group1_id, req_group2_id],
        departments: [department1_id, department2_id],
        grouped_visibility_options: 'all_agents',
        headers: agent1_headers
      )
      ann = view_announcement(id: id, headers: agent1_headers)['announcement']
      expect(ann['department_ids']).to include(department1_id, department2_id)
    end

    # ── Update from grouped visibility to other ──
    it 'updates from grouped to requesters_only', testID: '61657710' do
      id = create_base_announcement(
        visibility: 'grouped_visibility',
        extra: {
          'agent_groups' => [agent_group1_id, agent_group2_id],
          'groups' => [req_group1_id, req_group2_id],
          'departments' => [department1_id, department2_id],
          'grouped_visibility_options' => 'all_requesters',
          'visible_from' => (Time.current - 1.second).iso8601
        },
        headers: agent1_headers
      )
      update_announcement(
        id: id,
        visibility: 'requesters_only',
        send_email: true,
        additional_emails: ['test@test.com'],
        visible_in_portal: false,
        visible_till: nil,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['visibility']).to eq('requesters_only')
      expect(ann['agent_group_ids']).to be_nil
      expect(ann['group_ids']).to be_nil
      expect(ann['department_ids']).to be_nil
    end

    it 'clears grouped_visibility_options on visibility change', testID: '61657711' do
      id = create_base_announcement(
        visibility: 'grouped_visibility',
        extra: {
          'agent_groups' => [agent_group1_id],
          'groups' => [req_group1_id],
          'departments' => [department1_id],
          'grouped_visibility_options' => 'all_requesters',
          'visible_from' => (Time.current - 1.second).iso8601
        },
        headers: agent1_headers
      )
      update_announcement(id: id, visibility: 'requesters_only', headers: agent1_headers)
      expect(response).to have_http_status(:ok)
      expect(parsed_response.dig('announcement', 'grouped_visibility_options')).to be_nil
    end

    it 'updates send_email and additional_emails', testID: '61657712' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        send_email: true,
        additional_emails: ['test@test.com'],
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['send_email']).to be_truthy
      expect(ann['additional_emails']).to eq(['test@test.com'])
    end

    it 'disables send_email on update', testID: '61657713' do
      id = create_base_announcement(
        extra: {
          'send_email' => true,
          'additional_emails' => ['test@test.com']
        },
        headers: agent1_headers
      )
      update_announcement(
        id: id,
        send_email: false,
        additional_emails: [],
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['send_email']).to be_falsey
      expect(ann['additional_emails']).to eq([])
    end

    it 'verifies requesters_only update via GET - visibility', testID: '61657714' do
      id = create_base_announcement(
        visibility: 'grouped_visibility',
        extra: {
          'agent_groups' => [agent_group1_id],
          'groups' => [req_group1_id],
          'departments' => [department1_id],
          'grouped_visibility_options' => 'all_requesters',
          'visible_from' => (Time.current - 1.second).iso8601
        },
        headers: agent1_headers
      )
      update_announcement(id: id, visibility: 'requesters_only', headers: agent1_headers)
      ann = view_announcement(id: id, headers: agent1_headers)['announcement']
      expect(ann['visibility']).to eq('requesters_only')
      expect(ann['agent_group_ids']).to be_nil
    end

    it 'verifies requesters_only update via GET - send_email', testID: '61657715' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        send_email: true,
        additional_emails: ['test@test.com'],
        visible_in_portal: false,
        headers: agent1_headers
      )
      ann = view_announcement(id: id, headers: agent1_headers)['announcement']
      expect(ann['send_email']).to be_truthy
      expect(ann['additional_emails']).to eq(['test@test.com'])
    end

    it 'verifies update via GET - visible_in_portal false', testID: '61657716' do
      id = create_base_announcement(
        extra: { 'visible_in_portal' => true },
        headers: agent1_headers
      )
      update_announcement(
        id: id,
        visible_in_portal: false,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      view_announcement(id: id, headers: agent1_headers)
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['visible_in_portal']).to be_falsey
    end

    # ── Update grouped visibility IDs ──
    it 'updates group/dept ids within grouped visibility', testID: '61657717' do
      id = create_base_announcement(
        visibility: 'grouped_visibility',
        extra: {
          'agent_groups' => [agent_group1_id, agent_group2_id],
          'groups' => [req_group1_id],
          'departments' => [],
          'grouped_visibility_options' => 'all_requesters',
          'visible_from' => (Time.current - 1.second).iso8601,
          'visible_till' => (Time.current + 2.minutes).iso8601
        },
        headers: agent1_headers
      )
      update_announcement(
        id: id,
        agent_groups: [],
        groups: [req_group1_id, req_group2_id],
        departments: [department1_id, department2_id],
        grouped_visibility_options: nil,
        visible_till: (Time.current + 2.days).iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['agent_group_ids']).to eq([])
      expect(ann['group_ids']).to include(req_group1_id, req_group2_id)
      expect(ann['department_ids']).to include(department1_id, department2_id)
    end

    it 'verifies updated group/dept ids via GET', testID: '61657718' do
      id = create_base_announcement(
        visibility: 'grouped_visibility',
        extra: {
          'agent_groups' => [agent_group1_id],
          'groups' => [req_group1_id],
          'departments' => [],
          'grouped_visibility_options' => 'all_requesters',
          'visible_from' => (Time.current - 1.second).iso8601,
          'visible_till' => (Time.current + 2.minutes).iso8601
        },
        headers: agent1_headers
      )
      update_announcement(
        id: id,
        agent_groups: [],
        groups: [req_group1_id, req_group2_id],
        departments: [department1_id, department2_id],
        visible_till: (Time.current + 2.days).iso8601,
        headers: agent1_headers
      )
      ann = view_announcement(id: id, headers: agent1_headers)['announcement']
      expect(ann['group_ids']).to include(req_group1_id, req_group2_id)
      expect(ann['department_ids']).to include(department1_id, department2_id)
    end

    # ── Update validation: invalid values ──
    it 'rejects empty title on update', testID: '61657720' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(id: id, title: '', headers: agent1_headers)
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('title')
    end

    it 'rejects title > 255 chars on update', testID: '61657719' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(id: id, title: 'a' * 256, headers: agent1_headers)
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('title')
    end

    it 'rejects empty spaces in title on update', testID: '61657721' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(id: id, title: '     ', headers: agent1_headers)
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('title')
    end

    it 'rejects invalid visibility on update', testID: '61657722' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        visibility: 'every one',
        additional_emails: %w[test@test.com invalid_email],
        send_email: true,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('visibility')
    end

    it 'rejects invalid email in additional_emails on update', testID: '61657723' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        visibility: 'everyone',
        additional_emails: %w[test@test.com invalid_email],
        send_email: true,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      errors = parsed_response['errors']
      email_err = errors.find { |e| e['field'] == 'additional_emails' }
      expect(email_err).not_to be_nil
    end

    # ── Update validation: grouped visibility ──
    it 'rejects grouped_visibility without ids on update', testID: '61657724' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(id: id, visibility: 'grouped_visibility', headers: agent1_headers)
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('groups_or_departments')
    end

    it 'rejects incorrect group/dept ids on update', testID: '61657725' do
      id = create_base_announcement(
        visibility: 'grouped_visibility',
        extra: {
          'agent_groups' => [agent_group1_id],
          'groups' => [req_group1_id],
          'departments' => [department1_id],
          'grouped_visibility_options' => 'all_agents',
          'visible_from' => (Time.current - 1.second).iso8601
        },
        headers: agent1_headers
      )
      update_announcement(
        id: id,
        agent_groups: [999_999_991],
        groups: [999_999_992],
        departments: [999_999_993],
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      fields = parsed_response['errors'].map { |e| e['field'] }
      expect(fields & %w[agent_groups groups departments]).not_to be_empty
    end

    it 'rejects invalid grouped_visibility_options on update', testID: '61657726' do
      id = create_base_announcement(
        visibility: 'grouped_visibility',
        extra: {
          'agent_groups' => [agent_group1_id],
          'groups' => [req_group1_id],
          'departments' => [department1_id],
          'grouped_visibility_options' => 'all_agents',
          'visible_from' => (Time.current - 1.second).iso8601
        },
        headers: agent1_headers
      )
      update_announcement(id: id, grouped_visibility_options: 'agents', headers: agent1_headers)
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('grouped_visibility_options')
    end

    it 'rejects group ids when visibility is not grouped on update', testID: '61657727' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        agent_groups: [agent_group1_id],
        groups: [req_group1_id],
        departments: [department1_id],
        grouped_visibility_options: 'all_agents',
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      fields = parsed_response['errors'].map { |e| e['field'] }
      expect(fields).to include('grouped_visibility_options')
    end

    # ── Update validation: slack send_as ──
    it "rejects other user's email in send_as on update", testID: '61657728' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        additional_config: {
          'slack' => { 'enabled' => true, 'channel_ids' => [1, 2],
                       'send_as' => restricted_agent1['email'] }
        },
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('slack_send_as')
    end

    it 'rejects invalid email in send_as on update', testID: '61657729' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        additional_config: { 'slack' => { 'enabled' => true, 'send_as' => 'servicebot' } },
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('slack_send_as')
    end

    # ── Update authorization ──
    it 'denies update by restricted agent without edit privilege', testID: '61657730' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(id: id, visibility: 'everyone', headers: restricted_agent1_headers)
      expect(response).to have_http_status(:forbidden)
    end

    it 'denies update by agent without any announcement privilege', testID: '61657731' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(id: id, visibility: 'everyone', headers: restricted_agent2_headers)
      expect(response).to have_http_status(:forbidden)
    end

    # ── Update validation: date constraints ──
    it 'rejects prior visible_from on update', testID: '61657732' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        visible_from: (Time.current - 1.day).iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('visible_from')
    end

    it 'rejects visible_till earlier than visible_from on update', testID: '61657733' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        visible_from: (Time.current + 3.days).iso8601,
        visible_till: (Time.current - 2.days).iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('visible_till')
    end

    it 'rejects visible_from update on active announcement', testID: '61657734' do
      id = create_base_announcement(
        extra: {
          'visible_from' => (Time.current - 1.second).iso8601,
          'visible_till' => (Time.current + 2.minutes).iso8601,
          'agent_groups' => [agent_group1_id],
          'groups' => [req_group1_id],
          'departments' => [department1_id],
          'grouped_visibility_options' => 'all_agents'
        },
        visibility: 'grouped_visibility',
        headers: agent1_headers
      )
      update_announcement(
        id: id,
        visible_from: (Time.current + 1.day).iso8601,
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('visible_from')
    end

    it 'rejects unsupported date format on update', testID: '61657735' do
      id = create_base_announcement(headers: agent1_headers)
      update_announcement(
        id: id,
        visible_from: (Time.current + 1.day).strftime('%Y-%m-%d'),
        visible_till: (Time.current + 2.days).strftime('%Y-%m-%d'),
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      errors = parsed_response['errors']
      fields = errors.map { |e| e['field'] }
      expect(fields).to include('visible_from')
    end

    # ── email_all_audience update ──
    it 'updates email_all_audience to false', testID: '61708930' do
      id = create_base_announcement(
        visibility: 'grouped_visibility',
        extra: {
          'agent_groups' => [agent_group1_id],
          'groups' => [req_group1_id],
          'departments' => [department1_id],
          'grouped_visibility_options' => 'all_requesters',
          'visible_from' => (Time.current - 1.second).iso8601,
          'additional_config' => { 'email_all_audience' => true }
        },
        headers: agent1_headers
      )
      update_announcement(
        id: id,
        visibility: 'requesters_only',
        send_email: true,
        additional_emails: ['test@test.com'],
        visible_in_portal: false,
        visible_till: nil,
        additional_config: { 'email_all_audience' => false },
        headers: agent1_headers
      )
      expect(response).to have_http_status(:ok)
      ann = parsed_response['announcement']
      expect(ann['additional_config']['email_all_audience']).to be_falsey
    end

    it 'rejects non-boolean email_all_audience on update', testID: '61708927' do
      id = create_base_announcement(
        extra: {
          'send_email' => true,
          'visible_from' => (Time.current - 1.second).iso8601,
          'additional_config' => { 'email_all_audience' => true }
        },
        headers: agent1_headers
      )
      update_announcement(
        id: id,
        additional_config: { 'email_all_audience' => 1234 },
        headers: agent1_headers
      )
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['errors'][0]['field']).to eq('email_all_audience')
    end
  end
end
