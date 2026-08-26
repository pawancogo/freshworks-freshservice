# frozen_string_literal: true

RSpec.describe 'API Restricted Group Agent Approvals', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  let_it_be(:it_agent_role) { Account.current.roles.find_by(name: 'IT Agent') }
  let_it_be(:acc_admin_role) { Account.current.roles.account_admin_role }
  let_it_be(:it_supervisor_role) { Account.current.roles.find_by(name: 'IT Supervisor') }
  let(:default_agent_roles) do
    [
      { role_id: it_supervisor_role.id, assignment_scope: 'entire_helpdesk' },
      { role_id: acc_admin_role.id, assignment_scope: 'entire_helpdesk' }
    ]
  end

  let(:leader_agent) do
    result = create_agent(
      email: "leader_#{SecureRandom.hex(4)}@freshservice.com",
      first_name: 'Leader',
      roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }],
      headers: cookie_headers
    )
    User.find(result.dig('agent', 'id'))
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

  # -- PENDING APPROVAL ON CREATE --
  describe 'POST /api/_/agents' do
    it 'puts approval-required restricted group in member_of_pending_approval and sends approval email to leader', testID: '61658095' do
      normal_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", members: [leader_agent.id], headers: headers).dig('group')
      restricted_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", restricted: true, leaders: [leader_agent.id], members: [leader_agent.id], headers: headers).dig('group')
      approval_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", restricted: true, approval_required: true, leaders: [leader_agent.id], members: [leader_agent.id], headers: headers).dig('group')

      res = nil
      # Email is enqueued via Sidekiq (SecurityEmailNotification.send_with_sidekiq);
      # without inline!, the job never executes and no email is rendered for MockSmtp to capture.
      Sidekiq::Testing.inline! do
        res = create_agent(
          email: "agent_#{SecureRandom.hex(6)}@freshservice.com",
          first_name: Faker::Name.first_name,
          roles: default_agent_roles,
          headers: cookie_headers,
          member_of: [normal_group['id'], restricted_group['id'], approval_group['id']]
        )
      end

      expect(response).to have_http_status(:created)
      expect(res.dig('agent', 'member_of')).to include(normal_group['id'], restricted_group['id'])
      expect(res.dig('agent', 'member_of')).not_to include(approval_group['id'])
      expect(res.dig('agent', 'member_of_pending_approval')).to eq([approval_group['id']])

      approval_mail = @mock_smtp.delivered_mails.find { |m| m.subject.include?('Request for approval') }
      expect(approval_mail).to be_present
      expect(approval_mail.to).to include(leader_agent.email)
      expect(approval_mail.to).not_to include(admin_user.email)
    end
  end

  # -- PENDING APPROVAL ON UPDATE --
  describe 'PUT /api/_/agents/:id' do
    it 'puts restricted group in observer_of_pending_approval and sends approval email to leader', testID: '61658096' do
      normal_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", members: [leader_agent.id], headers: headers).dig('group')
      approval_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", restricted: true, approval_required: true, leaders: [leader_agent.id], members: [leader_agent.id], headers: headers).dig('group')

      agent_res = create_agent(email: "agent_#{SecureRandom.hex(6)}@freshservice.com", first_name: Faker::Name.first_name, roles: default_agent_roles, headers: cookie_headers, member_of: [normal_group['id']])
      agent_id = agent_res.dig('agent', 'id')

      res = nil
      @mock_smtp.clear_mails
      # Email is enqueued via Sidekiq (SecurityEmailNotification.send_with_sidekiq);
      # without inline!, the job never executes and no email is rendered for MockSmtp to capture.
      Sidekiq::Testing.inline! do
        res = update_agent(user_id: agent_id, headers: cookie_headers, observer_of: [approval_group['id']])
      end

      expect(response).to have_http_status(:ok)
      expect(res.dig('agent', 'member_of')).to include(normal_group['id'])
      expect(res.dig('agent', 'observer_of')).to be_empty
      expect(res.dig('agent', 'observer_of_pending_approval')).to eq([approval_group['id']])

      approval_mail = @mock_smtp.delivered_mails.find { |m| m.subject.include?('Request for approval') }
      expect(approval_mail).to be_present
      expect(approval_mail.to).to include(leader_agent.email)
      expect(approval_mail.to).not_to include(admin_user.email)
    end

    context 'error converting pending approval requests' do
      it 'returns error when converting pending observer to member', testID: '61658097' do
        normal_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", members: [leader_agent.id], headers: headers).dig('group')
        restricted_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", restricted: true, leaders: [leader_agent.id], members: [leader_agent.id], headers: headers).dig('group')
        approval_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", restricted: true, approval_required: true, leaders: [leader_agent.id], members: [leader_agent.id], headers: headers).dig('group')

        agent_res = create_agent(email: "agent_#{SecureRandom.hex(6)}@freshservice.com", first_name: Faker::Name.first_name, roles: default_agent_roles, headers: cookie_headers, member_of: [normal_group['id']])
        agent_id = agent_res.dig('agent', 'id')

        update_agent(user_id: agent_id, headers: cookie_headers, observer_of: [approval_group['id']])

        res = update_agent(user_id: agent_id, headers: cookie_headers, member_of: [approval_group['id'], restricted_group['id']])

        expect(response).to have_http_status(:bad_request)
        expect(res.dig('description')).to eq('Validation failed')
        expect(res.dig('errors', 0, 'field')).to eq('member_of')
        expect(res.dig('errors', 0, 'message')).to include("You cannot convert the user to member when an observer approval request is pending - #{approval_group['id']}")
        expect(res.dig('errors', 0, 'code')).to eq('invalid_value')
      end

      it 'returns error when converting pending member to observer', testID: '61658098' do
        approval_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", restricted: true, approval_required: true, leaders: [leader_agent.id], members: [leader_agent.id], headers: headers).dig('group')

        agent_res = create_agent(email: "agent_#{SecureRandom.hex(6)}@freshservice.com", first_name: Faker::Name.first_name, roles: default_agent_roles, headers: cookie_headers, member_of: [approval_group['id']])
        agent_id = agent_res.dig('agent', 'id')

        res = update_agent(user_id: agent_id, headers: cookie_headers, observer_of: [approval_group['id']])

        expect(response).to have_http_status(:bad_request)
        expect(res.dig('description')).to eq('Validation failed')
        expect(res.dig('errors', 0, 'field')).to eq('observer_of')
        expect(res.dig('errors', 0, 'message')).to include("You cannot convert the user to observer when a member approval request is pending - #{approval_group['id']}")
        expect(res.dig('errors', 0, 'code')).to eq('invalid_value')
      end
    end

    it 'allows adding normal groups while approvals are pending', testID: '61658099' do
      normal_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", members: [leader_agent.id], headers: headers).dig('group')
      approval_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", restricted: true, approval_required: true, leaders: [leader_agent.id], members: [leader_agent.id], headers: headers).dig('group')

      agent_res = create_agent(email: "agent_#{SecureRandom.hex(6)}@freshservice.com", first_name: Faker::Name.first_name, roles: default_agent_roles, headers: cookie_headers, member_of: [approval_group['id']])
      agent_id = agent_res.dig('agent', 'id')

      res = update_agent(user_id: agent_id, headers: cookie_headers, member_of: [approval_group['id'], normal_group['id']])

      expect(response).to have_http_status(:ok)
      expect(res.dig('agent', 'member_of')).to eq([normal_group['id']])
    end
  end

  # -- VIEW PENDING GROUPS --
  # Uses v2 show because private show (:private_api blueprint) does not include
  # PendingApprovalTransformer, so member_of_pending_approval is absent.
  describe 'GET /api/v2/agents/:id' do
    it 'shows pending approval groups in view response', testID: '61658100' do
      normal_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", members: [leader_agent.id], headers: headers).dig('group')
      approval_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", restricted: true, approval_required: true, leaders: [leader_agent.id], members: [leader_agent.id], headers: headers).dig('group')

      agent_res = create_agent(email: "agent_#{SecureRandom.hex(6)}@freshservice.com", first_name: Faker::Name.first_name, roles: default_agent_roles, headers: cookie_headers, member_of: [approval_group['id']])
      agent_id = agent_res.dig('agent', 'id')
      update_agent(user_id: agent_id, headers: cookie_headers, member_of: [approval_group['id'], normal_group['id']])

      json = get_agent_v2(user_id: agent_id, headers: headers)

      expect(response).to have_http_status(:ok)
      expect(json.dig('agent', 'member_of')).to eq([normal_group['id']])
      expect(json.dig('agent', 'observer_of')).to be_empty
      expect(json.dig('agent', 'member_of_pending_approval')).to eq([approval_group['id']])
      expect(json.dig('agent', 'observer_of_pending_approval')).to be_empty
    end
  end

  # -- REMOVE PENDING GROUP --
  describe 'PUT /api/_/agents/:id (remove pending group)' do
    it 'removes pending approval group and sends withdrawal email to leader', testID: '61658101' do
      approval_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", restricted: true, approval_required: true, leaders: [leader_agent.id], members: [leader_agent.id], headers: headers).dig('group')

      agent_res = create_agent(email: "agent_#{SecureRandom.hex(6)}@freshservice.com", first_name: Faker::Name.first_name, roles: default_agent_roles, headers: cookie_headers, member_of: [approval_group['id']])
      agent_id = agent_res.dig('agent', 'id')

      res = nil
      @mock_smtp.clear_mails
      Sidekiq::Testing.inline! do
        res = update_agent(user_id: agent_id, headers: cookie_headers, member_of: [], observer_of: [])
      end

      expect(response).to have_http_status(:ok)
      expect(res.dig('agent', 'member_of_pending_approval')).to be_empty

      withdrawal_mail = @mock_smtp.delivered_mails.find { |m| m.subject.include?('Approval request withdrawn') }
      expect(withdrawal_mail).to be_present
      expect(withdrawal_mail.to).to include(leader_agent.email)
      expect(withdrawal_mail.to).not_to include(admin_user.email)
    end
  end

  # -- LEADER CONVERSION --
  describe 'PUT /api/_/agents/:id (leader conversion)' do
    it 'maintains leader privilege when converting leader between member and observer', testID: '61658102' do
      normal_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", members: [leader_agent.id], headers: headers).dig('group')
      restricted_group = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", restricted: true, leaders: [leader_agent.id], members: [leader_agent.id], headers: headers).dig('group')
      create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", restricted: true, approval_required: true, leaders: [leader_agent.id], members: [leader_agent.id], headers: headers).dig('group')

      update_agent(user_id: leader_agent.id, headers: cookie_headers, observer_of: [restricted_group['id']])

      group_json = get_agent_group_v2(agent_group_id: restricted_group['id'], headers: headers)
      expect(group_json.dig('group', 'leaders')).to include(leader_agent.id)

      update_agent(user_id: leader_agent.id, headers: cookie_headers, member_of: [normal_group['id'], restricted_group['id']])

      group_json = get_agent_group_v2(agent_group_id: restricted_group['id'], headers: headers)
      expect(group_json.dig('group', 'leaders')).to include(leader_agent.id)
    end
  end

  # -- AGENT LIFECYCLE WITH PENDING APPROVALS --
  describe 'agent lifecycle with pending approval groups' do
    def create_all_group_types
      normal = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", members: [leader_agent.id], headers: headers).dig('group')
      restricted = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", restricted: true, leaders: [leader_agent.id], members: [leader_agent.id], headers: headers).dig('group')
      approval = create_agent_group_v2(name: "group_#{SecureRandom.hex(4)}", restricted: true, approval_required: true, leaders: [leader_agent.id], members: [leader_agent.id], headers: headers).dig('group')
      [normal, restricted, approval]
    end

    def create_agent_with_all_group_types
      groups = create_all_group_types
      agent_res = create_agent(
        email: "agent_#{SecureRandom.hex(6)}@freshservice.com",
        first_name: Faker::Name.first_name,
        roles: default_agent_roles,
        headers: cookie_headers,
        member_of: groups.map { |g| g['id'] }
      )
      agent_res.dig('agent', 'id')
    end

    it 'deactivates agent without sending withdrawal email', testID: '61658103' do
      agent_id = create_agent_with_all_group_types
      @mock_smtp.clear_mails

      Sidekiq::Testing.inline! do
        delete_agent(user_id: agent_id, headers: cookie_headers)
      end

      expect(response).to have_http_status(:ok)
      withdrawal_mails = @mock_smtp.delivered_mails.select { |m| m.subject.include?('Approval request withdrawn') }
      expect(withdrawal_mails).to be_empty
    end

    it 'clears group memberships after reactivation without re-sending approval email', testID: '61658104' do
      agent_id = create_agent_with_all_group_types

      delete_agent(user_id: agent_id, headers: cookie_headers)
      expect(response).to have_http_status(:ok)

      @mock_smtp.clear_mails
      Sidekiq::Testing.inline! do
        reactivate_agent(user_id: agent_id, headers: cookie_headers)
      end
      expect(response).to have_http_status(:ok)

      json = get_agent(user_id: agent_id, headers: cookie_headers)
      expect(json.dig('agent', 'member_of')).to eq([])

      approval_mails = @mock_smtp.delivered_mails.select { |m| m.subject.include?('Request for approval') }
      expect(approval_mails).to be_empty
    end

    it 'converts agent to requester without sending withdrawal email', testID: '61658105' do
      agent_id = create_agent_with_all_group_types
      @mock_smtp.clear_mails

      Sidekiq::Testing.inline! do
        convert_agent_to_requester(user_id: agent_id, headers: cookie_headers)
      end

      expect(response).to have_http_status(:ok)
      withdrawal_mails = @mock_smtp.delivered_mails.select { |m| m.subject.include?('Approval request withdrawn') }
      expect(withdrawal_mails).to be_empty
    end

    it 'forgets agent without sending withdrawal email', testID: '61658106' do
      agent_id = create_agent_with_all_group_types
      @mock_smtp.clear_mails

      Sidekiq::Testing.inline! do
        forget_agent(user_id: agent_id, headers: cookie_headers)
      end

      expect(response).to have_http_status(:no_content)
      withdrawal_mails = @mock_smtp.delivered_mails.select { |m| m.subject.include?('Approval request withdrawn') }
      expect(withdrawal_mails).to be_empty
    end
  end
end
