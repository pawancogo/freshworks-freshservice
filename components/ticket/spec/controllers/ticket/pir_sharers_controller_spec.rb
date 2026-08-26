# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::PirSharersController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }

  include TicketHelper
  include GroupHelper
  include ControllerTestHelper
  include TestCaseMethods
  include Ticket::TicketsTestHelper
  include WorkspacesHelper
  include UsersHelper
  include RolesHelper
  include Ticket::PostIncidentReportHelper

  setup :activate_authlogic

  before do
    @account.reload
    @account.make_current
    allow(CloudAdapter::Storage).to receive(:store)
    set_request_params

    # Enable major incident feature for PIR
    unless @account.features.major_incident?
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        @account.features.major_incident.create
      end
    end

    # Create test ticket and PIR
    Current::MajorIncident.mim_event!
    @test_ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
    @pir = FactoryBot.create(:post_incident_report,
                             ticket: @test_ticket,
                             account_id: @account.id,
                             workspace_id: @test_ticket.workspace_id,
                             updated_by: @agent.id)
    # Set PIR to published state
    @pir.send(:set_access_token)
    @pir.save!
    @pir.update_column(:state, Helpdesk::PostIncidentReport.states[:published])
    @pir.reload
  end

  def wrap_cname(params)
    { pir_sharer: params }
  end

  # Helper to create a user with both required privileges
  def create_privileged_agent
    role = create_role({
      name: "PIR_Share_role_#{(Time.now.to_f * 1000).to_i}",
      privilege_list: %w[create_post_incident_report manage_post_incident_report manage_tickets]
    })
    add_test_agent(@account, { role: role.id })
  end

  # Helper to create users for sharing
  def create_shareable_users(count = 3)
    Array.new(count) { add_test_agent(@account) }
  end

  describe 'POST #create' do
    context 'when user has proper privileges' do
      before do
        @privileged_agent = create_privileged_agent
        log_in(@privileged_agent)
        set_request_auth_headers(@privileged_agent)
        stub_private_api
      end

      it 'creates sharers successfully with valid sharer_ids' do
        users = create_shareable_users(2)
        sharer_ids = users.map(&:id).join(',')

        expect do
          post :create, construct_params(
            { ticket_id: @test_ticket.display_id, post_incident_report_id: @pir.display_id },
            { sharer_ids: sharer_ids }
          )
        end.to change(@pir.sharers, :count).by(2)

        expect(response).to have_http_status(:ok)
      end

      it 'creates sharers with email_content' do
        users = create_shareable_users(1)
        sharer_ids = users.map(&:id).join(',')

        post :create, construct_params(
          { ticket_id: @test_ticket.display_id, post_incident_report_id: @pir.display_id },
          { sharer_ids: sharer_ids, email_content: 'Please review this PIR' }
        )

        expect(response).to have_http_status(:ok)
        expect(@pir.sharers.count).to eq(1)
      end

      it 'returns 400 when pir_sharer params are missing' do
        post :create, construct_params(
          { ticket_id: @test_ticket.display_id, post_incident_report_id: @pir.display_id }
        )

        expect(response).to have_http_status(:bad_request)
      end

      it 'returns 400 when sharer_ids are missing' do
        post :create, construct_params(
          { ticket_id: @test_ticket.display_id, post_incident_report_id: @pir.display_id },
          { email_content: 'content' }
        )

        expect(response).to have_http_status(:bad_request)
      end

      it 'returns error for invalid sharer_ids format' do
        post :create, construct_params(
          { ticket_id: @test_ticket.display_id, post_incident_report_id: @pir.display_id },
          { sharer_ids: 'abc,def' }
        )

        expect(response).to have_http_status(:bad_request)
      end

      it 'returns error when user IDs do not exist' do
        post :create, construct_params(
          { ticket_id: @test_ticket.display_id, post_incident_report_id: @pir.display_id },
          { sharer_ids: '999999,888888' }
        )

        # Validation returns 404 (not_found) for non-existent users
        expect(response).to have_http_status(:not_found)
      end

      it 'ignores duplicate sharers' do
        users = create_shareable_users(2)
        # Add first user as sharer already
        @pir.sharers.create!(
          account_id: @account.id,
          user_id: users.first.id,
          module_type: Itil::Sharer::MODULE_TYPES[:post_incident_report]
        )

        sharer_ids = users.map(&:id).join(',')

        # Only new user added
        expect do
          post :create, construct_params(
            { ticket_id: @test_ticket.display_id, post_incident_report_id: @pir.display_id },
            { sharer_ids: sharer_ids }
          )
        end.to change(@pir.sharers, :count).by(1)
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when PIR is not published' do
      before do
        @privileged_agent = create_privileged_agent
        log_in(@privileged_agent)
        set_request_auth_headers(@privileged_agent)
        stub_private_api
        @pir.update_column(:state, 1) # Draft state
      end

      it 'returns error when PIR is in draft state' do
        users = create_shareable_users(1)
        sharer_ids = users.map(&:id).join(',')

        post :create, construct_params(
          { ticket_id: @test_ticket.display_id, post_incident_report_id: @pir.display_id },
          { sharer_ids: sharer_ids }
        )

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    # After FS-364873 fix, load_parent runs before PIR privilege checks. A default admin agent can see the
    # ticket and has PIR privileges. Use an agent with manage_tickets (can load ticket/PIR) but without
    # create/manage PIR so check_pir_sharers_privilege returns 403 — not 404 from load_parent.
    context 'when user lacks PIR share privileges' do
      before do
        role = create_role(
          name: "Manage_tickets_no_pir_#{Time.zone.now.to_f}",
          privilege_list: %w[manage_tickets edit_ticket_properties view_contacts],
          modules_scope: { 'tickets_scope' => '0' }
        )
        @agent_without_pir_privileges = add_test_agent(@account, { role: role.id })
        log_in(@agent_without_pir_privileges)
        set_request_auth_headers(@agent_without_pir_privileges)
        stub_private_api
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: POST create with sharer_ids when the agent has neither create_post_incident_report nor manage_post_incident_report privilege
      # Impact: Ensures the PIR sharers access gate denies agents who can view the ticket/PIR but lack any PIR privilege, preventing unauthorized share operations
      it 'returns 403 forbidden' do
        users = create_shareable_users(1)
        sharer_ids = users.map(&:id).join(',')

        post :create, construct_params(
          { ticket_id: @test_ticket.display_id, post_incident_report_id: @pir.display_id },
          { sharer_ids: sharer_ids }
        )

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when user has only one of the two PIR privileges' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: POST create with sharer_ids when the agent has create_post_incident_report but not manage_post_incident_report
      # Impact: Ensures PIR sharers access requires both privileges; agents with only create cannot add sharers
      it 'denies access with only create_post_incident_report' do
        role = create_role(
          name: "Create_pir_only_#{Time.zone.now.to_f}",
          privilege_list: %w[create_post_incident_report manage_tickets]
        )
        agent = add_test_agent(@account, { role: role.id })
        log_in(agent)
        set_request_auth_headers(agent)
        stub_private_api

        users = create_shareable_users(1)
        post :create, construct_params(
          { ticket_id: @test_ticket.display_id, post_incident_report_id: @pir.display_id },
          { sharer_ids: users.map(&:id).join(',') }
        )

        expect(response).to have_http_status(:forbidden)
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: POST create with sharer_ids when the agent has manage_post_incident_report but not create_post_incident_report
      # Impact: Ensures PIR sharers access requires both privileges; agents with only manage cannot add sharers
      it 'denies access with only manage_post_incident_report' do
        role = create_role(
          name: "Manage_pir_only_#{Time.zone.now.to_f}",
          privilege_list: %w[manage_post_incident_report manage_tickets]
        )
        agent = add_test_agent(@account, { role: role.id })
        log_in(agent)
        set_request_auth_headers(agent)
        stub_private_api

        users = create_shareable_users(1)
        post :create, construct_params(
          { ticket_id: @test_ticket.display_id, post_incident_report_id: @pir.display_id },
          { sharer_ids: users.map(&:id).join(',') }
        )

        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when ticket or PIR does not exist' do
      before do
        @privileged_agent = create_privileged_agent
        log_in(@privileged_agent)
        set_request_auth_headers(@privileged_agent)
        stub_private_api
      end

      it 'returns 404 for non-existent ticket' do
        post :create, construct_params(
          { ticket_id: 999999, post_incident_report_id: @pir.display_id },
          { sharer_ids: '1' }
        )

        expect(response).to have_http_status(:not_found)
      end

      it 'returns 404 for non-existent PIR' do
        post :create, construct_params(
          { ticket_id: @test_ticket.display_id, post_incident_report_id: 999999 },
          { sharer_ids: '1' }
        )

        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe '#allowed_to_access?' do
    it 'returns true when both PIR privileges apply to the loaded PIR (@item)' do
      agent = create_privileged_agent
      log_in(agent)
      set_request_auth_headers(agent)
      stub_private_api

      get :index, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s
      })

      expect(response).to have_http_status(:ok)
      expect(controller.instance_variable_get(:@item)).to be_a(Helpdesk::PostIncidentReport)
      expect(controller.send(:allowed_to_access?)).to be true
    end

    it 'returns false when create_post_incident_report passes but manage_post_incident_report does not' do
      role = create_role(
        name: "Create_only_allowed_to_access_#{Time.zone.now.to_f}",
        privilege_list: %w[create_post_incident_report manage_tickets]
      )
      agent = add_test_agent(@account, { role: role.id })
      log_in(agent)
      set_request_auth_headers(agent)
      stub_private_api

      get :index, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s
      })

      expect(response).to have_http_status(:forbidden)
      expect(controller.send(:allowed_to_access?)).to be false
    end
  end

  describe 'GET #index' do
    before do
      @privileged_agent = create_privileged_agent
      log_in(@privileged_agent)
      set_request_auth_headers(@privileged_agent)
      stub_private_api

      # Create some sharers
      @sharers = create_shareable_users(5)
      @sharers.each do |user|
        @pir.sharers.create!(
          account_id: @account.id,
          user_id: user.id,
          module_type: Itil::Sharer::MODULE_TYPES[:post_incident_report]
        )
      end
    end

    it 'returns sharers list' do
      get :index, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s
      })

      expect(response).to have_http_status(:ok)
      json_response = JSON.parse(response.body)
      expect(json_response['sharers']).to be_present
      expect(json_response['sharers'].length).to eq(5)
    end

    it 'returns only IDs when fields=id' do
      get :index, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s,
        fields: 'id'
      })

      expect(response).to have_http_status(:ok)
      json_response = JSON.parse(response.body)
      expect(json_response['sharers']).to be_present
      expect(json_response['sharers'].first.keys).to include('id', 'created_at')
    end

    it 'returns selective fields when specified' do
      get :index, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s,
        fields: 'id,name,email'
      })

      expect(response).to have_http_status(:ok)
      json_response = JSON.parse(response.body)
      expect(json_response['sharers']).to be_present
    end

    it 'supports search with q parameter' do
      target_user = @sharers.first
      get :index, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s,
        q: target_user.name[0..3]
      })

      expect(response).to have_http_status(:ok)
    end

    it 'supports pagination' do
      get :index, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s,
        page: '1',
        per_page: '2'
      })

      expect(response).to have_http_status(:ok)
      json_response = JSON.parse(response.body)
      expect(json_response['sharers'].length).to eq(2)
      expect(json_response['meta']).to be_present
    end

    it 'supports ordering by agent' do
      get :index, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s,
        order_by: 'agent',
        order_type: 'asc'
      })

      expect(response).to have_http_status(:ok)
    end

    it 'returns all user fields when fields includes email, avatar_url, agent' do
      get :index, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s,
        fields: 'id,name,email,avatar_url,agent'
      })

      expect(response).to have_http_status(:ok)
      json_response = JSON.parse(response.body)
      expect(json_response['sharers']).to be_present
      first_sharer = json_response['sharers'].first
      expect(first_sharer).to have_key('id')
      expect(first_sharer).to have_key('name')
      expect(first_sharer).to have_key('email')
      expect(first_sharer).to have_key('avatar_url')
      expect(first_sharer).to have_key('agent')
      expect(first_sharer).to have_key('created_at')
    end

    it 'returns error for invalid fields' do
      get :index, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s,
        fields: 'invalid_field'
      })

      expect(response).to have_http_status(:bad_request)
    end
  end

  describe 'DELETE #destroy' do
    before do
      @privileged_agent = create_privileged_agent
      log_in(@privileged_agent)
      set_request_auth_headers(@privileged_agent)
      stub_private_api

      # Create some sharers
      @sharers = create_shareable_users(3)
      @sharers.each do |user|
        @pir.sharers.create!(
          account_id: @account.id,
          user_id: user.id,
          module_type: Itil::Sharer::MODULE_TYPES[:post_incident_report]
        )
      end
    end

    it 'revokes access for specified sharers' do
      sharer_ids = @sharers.first(2).map(&:id).join(',')

      expect do
        delete :destroy, controller_params({
          ticket_id: @test_ticket.display_id.to_s,
          post_incident_report_id: @pir.display_id.to_s,
          sharer_ids: sharer_ids
        })
      end.to change(@pir.sharers, :count).by(-2)

      expect(response).to have_http_status(:no_content)
    end

    it 'returns error when sharer_ids are missing' do
      delete :destroy, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s
      })

      expect(response).to have_http_status(:bad_request)
    end

    it 'returns error for invalid sharer_ids format' do
      delete :destroy, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s,
        sharer_ids: 'abc,def'
      })

      expect(response).to have_http_status(:bad_request)
    end

    it 'returns 404 when sharers not found' do
      delete :destroy, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s,
        sharer_ids: '999999,888888'
      })

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'DELETE #all' do
    before do
      @privileged_agent = create_privileged_agent
      log_in(@privileged_agent)
      set_request_auth_headers(@privileged_agent)
      stub_private_api

      # Create some sharers
      @sharers = create_shareable_users(5)
      @sharers.each do |user|
        @pir.sharers.create!(
          account_id: @account.id,
          user_id: user.id,
          module_type: Itil::Sharer::MODULE_TYPES[:post_incident_report]
        )
      end
    end

    it 'revokes access for all sharers' do
      expect do
        delete :all, controller_params({
          ticket_id: @test_ticket.display_id.to_s,
          post_incident_report_id: @pir.display_id.to_s
        })
      end.to change(@pir.sharers, :count).from(5).to(0)

      expect(response).to have_http_status(:no_content)
    end

    it 'succeeds even when there are no sharers' do
      @pir.sharers.delete_all

      delete :all, controller_params({
        ticket_id: @test_ticket.display_id.to_s,
        post_incident_report_id: @pir.display_id.to_s
      })

      expect(response).to have_http_status(:no_content)
    end
  end

  describe 'Restricted groups' do
    before do
      @account.add_feature(:secret_groups)
      allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)

      @restricted_group = create_group(@account, { restricted: true })
      @restricted_group.update_column(:restricted, true)

      Current::MajorIncident.mim_event!
      @restricted_ticket = create_ticket({ ticket_type: TicketConstants::MAJOR_INCIDENT }, @restricted_group)
      @restricted_pir = FactoryBot.create(:post_incident_report,
                                          ticket: @restricted_ticket,
                                          account_id: @account.id,
                                          workspace_id: @restricted_ticket.workspace_id,
                                          updated_by: @agent.id)
      @restricted_pir.send(:set_access_token)
      @restricted_pir.save!
      @restricted_pir.update_column(:state, Helpdesk::PostIncidentReport.states[:published])
      @restricted_pir.reload
    end

    context 'when sharing with agent not in restricted group' do
      before do
        @privileged_agent = create_privileged_agent
        # Add privileged agent to restricted group for access
        AgentGroup.create!(account_id: @account.id, user_id: @privileged_agent.id, group_id: @restricted_group.id)
        log_in(@privileged_agent)
        set_request_auth_headers(@privileged_agent)
        stub_private_api
      end

      it 'returns error when trying to share with agent not in restricted group' do
        non_group_agent = add_test_agent(@account)

        post :create, construct_params(
          { ticket_id: @restricted_ticket.display_id, post_incident_report_id: @restricted_pir.display_id },
          { sharer_ids: non_group_agent.id.to_s }
        )

        # Returns 403 when the sharer doesn't have access to the restricted group
        expect(response).to have_http_status(:forbidden)
      end

      it 'allows sharing with agent in restricted group' do
        group_agent = add_test_agent(@account)
        AgentGroup.create!(account_id: @account.id, user_id: group_agent.id, group_id: @restricted_group.id)

        post :create, construct_params(
          { ticket_id: @restricted_ticket.display_id, post_incident_report_id: @restricted_pir.display_id },
          { sharer_ids: group_agent.id.to_s }
        )

        expect(response).to have_http_status(:ok)
      end
    end
  end
end
