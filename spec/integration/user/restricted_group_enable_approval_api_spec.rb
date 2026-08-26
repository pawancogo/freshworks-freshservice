# frozen_string_literal: true

RSpec.describe 'API Restricted Group Enable Approval', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper

  before_all do
    @account = make_account_current
    Workspace.primary_workspace.make_current

    @admin_user = User.find_by(email: 'sample@freshservice.com')

    @agents = Array.new(5) do
      create(:user_agent, account: @account,
             email: "agent_#{SecureRandom.hex(6)}@freshservice.com",
             name: Faker::Name.first_name)
    end
  end

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(@admin_user)
    }
  end

  before do
    @account.make_current

    @account.clear_account_features_cache
    @account.features.reload

    @account.enable_restricted_groups_in_secondary_workspaces!
    enable_feature(:secret_groups)
    enable_feature(:agent_assignability)

    @mock_smtp = MockSmtp.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
    allow(Mail).to receive(:delivery_method).and_return(@mock_smtp)
    @original_perform_deliveries = ActionMailer::Base.perform_deliveries
    ActionMailer::Base.perform_deliveries = true
  end

  after do
    @mock_smtp&.clear_mails
    ActionMailer::Base.perform_deliveries = @original_perform_deliveries
    make_account_current
    @account.clear_restricted_groups_in_secondary_workspaces!
    disable_feature(:secret_groups)
    disable_feature(:agent_assignability)
  end

  # -- Helpers --

  def restore_test_context
    @account.make_current
    ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first
    ws&.make_current
  end

  def setup_group(attrs = {})
    restore_test_context
    result = create_agent_group_v2(
      name: attrs.delete(:name) || "group_#{SecureRandom.hex(4)}",
      description: attrs.delete(:description) || "test group #{SecureRandom.hex(4)}",
      auto_ticket_assign: attrs.key?(:auto_ticket_assign) ? attrs.delete(:auto_ticket_assign) : true,
      unassigned_for: attrs.delete(:unassigned_for) || '30m',
      headers: headers,
      **attrs
    )
    raise Integration::SetupError, "Group creation failed (#{response.status}): #{response.body}" unless response.successful?
    result['group']
  end

  # ============================================================
  # GROUP APPROVAL_REQUIRED ATTRIBUTE
  # ============================================================

  describe 'POST /api/v2/groups' do
    it 'defaults approval_required to false when creating group without restricted attribute',
       testID: '61658071' do
      group = setup_group(
        agent_ids: [@admin_user.id],
        auto_ticket_assign: true,
        escalate_to: @admin_user.id
      )

      expect(group['approval_required']).to be(false)
    end

    it 'returns validation error when creating group with approval_required but without restricted',
       testID: '61658073' do
      create_agent_group_v2(
        name: "group_#{SecureRandom.hex(4)}",
        approval_required: true,
        headers: headers
      )

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      expect(json['description']).to eq('Validation failed')
      expect(json.dig('errors', 0, 'field')).to eq('approval_required')
      expect(json.dig('errors', 0, 'message')).to eq('You cannot set approval for a non restricted group')
      expect(json.dig('errors', 0, 'code')).to eq('invalid_value')
    end

    it 'creates restricted group with approval_required and sends email to leaders',
       testID: '61658074' do
      group = nil
      Sidekiq::Testing.inline! do
        group = setup_group(
          restricted: true,
          members: [@agents[0].id, @agents[1].id],
          leaders: [@agents[0].id],
          approval_required: true
        )
      end

      expect(group['approval_required']).to be(true)

      approval_mail = @mock_smtp.delivered_mails.find { |m| m.subject.include?('Approvals enabled') }
      expect(approval_mail).to be_present
      expect(approval_mail.to).to include(@agents[0].email)

      non_leader_mails = @mock_smtp.delivered_mails.select do |m|
        m.subject.include?('Approvals enabled') && m.to.include?(@agents[1].email)
      end
      expect(non_leader_mails).to be_empty

      admin_mails = @mock_smtp.delivered_mails.select do |m|
        m.subject.include?('Approvals enabled') && m.to.include?(@admin_user.email)
      end
      expect(admin_mails).to be_empty
    end
  end

  describe 'PUT /api/v2/groups/:id' do
    it 'returns validation error when enabling approval_required on non-restricted group',
       testID: '61658072' do
      group = setup_group

      update_agent_group_v2(
        agent_group_id: group['id'],
        name: "updated_#{SecureRandom.hex(4)}",
        approval_required: true,
        headers: headers
      )

      expect(response).to have_http_status(:bad_request)
      res = parse_response_body
      expect(res['description']).to eq('Validation failed')
      expect(res.dig('errors', 0, 'field')).to eq('approval_required')
      expect(res.dig('errors', 0, 'message')).to eq('You cannot set approval for a non restricted group')
      expect(res.dig('errors', 0, 'code')).to eq('invalid_value')
    end
  end

  describe 'GET /api/v2/groups/:id' do
    it 'shows approval_required=true in group view response',
       testID: '61658075' do
      group = setup_group(
        restricted: true,
        leaders: [@agents[0].id],
        members: [@agents[0].id],
        approval_required: true
      )

      restore_test_context
      get_agent_group_v2(agent_group_id: group['id'], headers: headers)

      expect(response).to have_http_status(:ok)
      json = parse_response_body
      expect(json.dig('group', 'approval_required')).to be(true)
    end
  end

  describe 'GET /api/v2/groups' do
    it 'includes approval_required attribute in all groups response',
       testID: '61658076' do
      setup_group
      setup_group(
        restricted: true,
        leaders: [@agents[0].id],
        members: [@agents[0].id],
        approval_required: true
      )

      restore_test_context
      json = list_agent_groups_v2(page: 1, headers: {
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(@admin_user)
      })

      expect(response).to have_http_status(:ok),
        -> { "List groups failed (#{response.status}): #{response.body}" }
      aggregate_failures do
        json['groups'].each do |group|
          expect(group).to have_key('approval_required')
        end
      end
    end
  end

  # testID: 61658077 — Audit log verification for "Enabled Approval" action.
  # The automation spec uses browser page objects (@audit_log.go_to_auditlog_and_apply_filter)
  # which cannot be converted to a pure API request spec. This testID requires
  # a separate browser/system test or manual verification.

  # ============================================================
  # PENDING APPROVAL BEHAVIOR
  # ============================================================

  describe 'pending approval on group creation' do
    it 'shows newly added members/observers in pending list when approval_required',
       testID: '61658078' do
      group = setup_group(
        restricted: true,
        members: [@agents[0].id, @agents[1].id],
        observers: [@agents[2].id, @agents[3].id],
        leaders: [@agents[0].id, @agents[3].id],
        approval_required: true
      )

      expect(group['members_pending_approval']).to include(@agents[1].id)
      expect(group['observers_pending_approval']).to include(@agents[2].id)
      expect(group['approval_required']).to be(true)
    end
  end

  describe 'PUT /api/v2/groups/:id (pending approval validations)' do
    it 'returns errors when converting agents between roles while pending approval',
       testID: '61658082' do
      group = setup_group(
        restricted: true,
        members: [@agents[0].id, @agents[1].id],
        observers: [@agents[2].id, @agents[3].id],
        leaders: [@agents[0].id, @agents[3].id],
        approval_required: true
      )

      update_agent_group_v2(
        agent_group_id: group['id'],
        members: [@agents[0].id, @agents[2].id],
        observers: [@agents[1].id, @agents[3].id],
        leaders: [@agents[0].id, @agents[3].id, @agents[2].id],
        headers: headers
      )

      expect(response).to have_http_status(:bad_request)
      res = parse_response_body

      members_error = res['errors'].find { |e| e['field'] == 'members' }
      expect(members_error).to be_present
      expect(members_error['message']).to include(
        "You cannot convert the user to member when an observer approval request is pending - #{@agents[2].id}"
      )
      expect(members_error['code']).to eq('invalid_value')

      observers_error = res['errors'].find { |e| e['field'] == 'observers' }
      expect(observers_error).to be_present
      expect(observers_error['message']).to include(
        "You cannot convert the user to observer when a member approval request is pending - #{@agents[1].id}"
      )
      expect(observers_error['code']).to eq('invalid_value')

      leaders_error = res['errors'].find { |e| e['field'] == 'leaders' }
      expect(leaders_error).to be_present
      expect(leaders_error['message']).to include(
        "You cannot grant group leader permission to a user when his addition approval is pending - #{@agents[2].id}"
      )
      expect(leaders_error['code']).to eq('invalid_value')
    end

    it 'returns error when adding agent as leader who is not yet approved as member or observer',
       testID: '61658079' do
      group = setup_group(
        restricted: true,
        members: [@agents[0].id, @agents[1].id],
        observers: [@agents[2].id, @agents[3].id],
        leaders: [@agents[0].id, @agents[3].id],
        approval_required: true
      )

      update_agent_group_v2(
        agent_group_id: group['id'],
        observers: [@agents[4].id],
        leaders: [@agents[0].id, @agents[3].id, @agents[4].id],
        headers: headers
      )

      expect(response).to have_http_status(:bad_request)
      res = parse_response_body

      leaders_error = res['errors'].find { |e| e['field'] == 'leaders' }
      expect(leaders_error).to be_present
      expect(leaders_error['message']).to include(
        'A group leader should be either a member or an observer of the group'
      )
      expect(leaders_error['code']).to eq('invalid_value')
    end

    it 'allows re-adding same agents already in awaiting approval without errors',
       testID: '61658080' do
      group = setup_group(
        restricted: true,
        members: [@agents[0].id, @agents[1].id],
        observers: [@agents[2].id, @agents[3].id],
        leaders: [@agents[0].id, @agents[3].id],
        approval_required: true
      )

      update_agent_group_v2(
        agent_group_id: group['id'],
        members: [@agents[0].id, @agents[1].id],
        observers: [@agents[2].id, @agents[3].id],
        headers: headers
      )

      expect(response).to have_http_status(:ok)
      res = parse_response_body
      expect(res['errors']).to be_nil
    end

    it 'returns invalid field error when passing members_pending_approval as input',
       testID: '61658081' do
      group = setup_group(
        restricted: true,
        members: [@agents[0].id, @agents[1].id],
        observers: [@agents[2].id, @agents[3].id],
        leaders: [@agents[0].id, @agents[3].id],
        approval_required: true
      )

      update_agent_group_v2(
        agent_group_id: group['id'],
        members_pending_approval: [@agents[4].id],
        leaders: [@agents[0].id, @agents[3].id, @agents[4].id],
        headers: headers
      )

      expect(response).to have_http_status(:bad_request)
      res = parse_response_body
      pending_error = res['errors'].find { |e| e['field'] == 'members_pending_approval' }
      expect(pending_error).to be_present
      expect(pending_error['message']).to include('Unexpected/invalid field in request')
      expect(pending_error['code']).to eq('invalid_field')
    end
  end
end
