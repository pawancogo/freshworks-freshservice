# frozen_string_literal: true
require 'rspec'
require 'spec_helper'

RSpec.describe Channel::CollaborationController, type: :controller, v2_controller: true do
  include TicketHelper
  include WorkspaceHelper
  include ControllerTestHelper
  include UsersHelper
  include AgentHelper
  before { setup }

  def setup
    super
    login_admin
    allow_any_instance_of(Account).to receive(:msteams_app).and_return(true)
    allow_any_instance_of(Account).to receive(:slack_app).and_return(true)
    @collab_mock = instance_double('Itil::Collab', present?: true, group_id: 123, created_by: @agent.id)
    @collabs_mock = double('ActiveRecord::Relation', detect: @collab_mock)
    @ticket = create_ticket({subject: 'Test ticket for collab', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id})
    @meeting_mock = instance_double('Itil::CollabMeeting', present?: true, id: 1, context: @ticket)
  end

  it 'test should error out api if account is not v2' do
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
    call_aggregated_list('ticket', 80)
    expect(response).to have_http_status(:bad_request)
    expect(response.body.include?(ErrorConstants::ERROR_MESSAGES[:collab_not_supported_on_fresh_id_V1])).to be_truthy
  end

  it 'test should give missing tool error if tool is not provided in apis' do
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    allow(::Config.collaboration).to receive(:config).and_return({ ms_teams: { enabled: true }, zoom: { enabled: true }, slack: { enabled: true } })
    call_aggregated_list('zoom', 'ticket', 80)
    expect(response).to have_http_status(:bad_request)
    expect(JSON.parse(response.body).with_indifferent_access[:errors].first[:field]).to eq('tool')
  end

  context 'when collaboration is disabled from admin page' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    it 'should give operation not allowed error code for ms teams' do
      allow(::Config.collaboration).to receive(:config).and_return({ ms_teams: { enabled: false }, zoom: { enabled: true }, slack: { enabled: true } })
      call_aggregated_list('ticket', 80)
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body).with_indifferent_access[:errors].first[:code]).to eq('operation_not_allowed')
    end

    it 'should give operation not allowed error code for slack' do
      allow(::Config.collaboration).to receive(:config).and_return({ ms_teams: { enabled: true }, zoom: { enabled: true }, slack: { enabled: false } })
      call_aggregated_list('slack', 'ticket', 80)
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body).with_indifferent_access[:errors].first[:code]).to eq('operation_not_allowed')
    end
  end

  describe '#get_threads' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    context 'when collaboration is enabled from admin page' do
      it 'should allow get threads api for ms_teams' do
        allow(::Config.collaboration).to receive(:config).and_return({ ms_teams: { enabled: true }, zoom: { enabled: false }, slack: { enabled: false } })
        mock_get_request(COLLAB_THREADS_URL, { realm: 'ms_teams', include: 'members,members_count,realm_channel_url,realm_thread_url' }, generate_thread_response_body.to_json, 200)
        collab_obj = Itil::Collab.new(context: @ticket, user: @agent, group_id: 7839866231326665753)
        collab_obj.save
        call_aggregated_list('tickets', @ticket.display_id)
        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body)).to match_json_expression(thread_response_reconciled_body(@agent.id))
      end

      it 'should allow get threads api for slack' do
        allow(::Config.collaboration).to receive(:config).and_return({ ms_teams: { enabled: false }, zoom: { enabled: false }, slack: { enabled: true } })
        mock_get_request(COLLAB_THREADS_URL, { realm: 'slack', include: 'members,members_count,realm_channel_url,realm_thread_url' }, generate_thread_response_body.to_json, 200)
        collab_obj = Itil::Collab.new(channel: 'slack', context: @ticket, user: @agent, group_id: 7839866231326665753)
        collab_obj.save
        call_aggregated_list('slack', 'tickets', @ticket.display_id)
        expect(response).to have_http_status(:success)
        expect(JSON.parse(response.body)).to match_json_expression(thread_response_reconciled_body(@agent.id))
      end
    end

    describe 'when get threads api is called' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      end

      context 'when collab entries is not present' do
        it 'test for non existing collaboration data on valid context item should return empty collaboration data for ms_teams' do
          call_aggregated_list('tickets', @ticket.display_id)
          expect(response).to have_http_status(:success)
          expect(JSON.parse(response.body)).to match_json_expression({ data: [] })
        end

        it 'test for non existing collaboration data on valid context item should return empty collaboration data for slack' do
          call_aggregated_list('slack', 'tickets', @ticket.display_id)
          expect(response).to have_http_status(:success)
          expect(JSON.parse(response.body)).to match_json_expression({ data: [] })
        end
      end

      context 'when collab entries is present for ms_teams' do
        before(:each) do
          @collab_obj = Itil::Collab.new(context: @ticket, user: @agent, group_id: 123)
          @collab_obj.save
        end

        it 'test should give collaboration data when valid context id is given for ms_teams and channel entry is not present in our db' do
          mock_get_request(COLLAB_THREADS_URL, { realm: 'ms_teams', include: 'members,members_count,realm_channel_url,realm_thread_url' }, generate_thread_response_body.to_json, 200)
          call_aggregated_list('tickets', @ticket.display_id)
          expect(response).to have_http_status(:success)
          expect(JSON.parse(response.body)).to match_json_expression(thread_response_reconciled_body(nil))
        end

        it 'test should give collaboration data when valid context id is given for ms_teams and stale data is deleted in our db' do
          mock_get_request(COLLAB_THREADS_URL, { realm: 'ms_teams', include: 'members,members_count,realm_channel_url,realm_thread_url' }, generate_thread_response_body.to_json, 200)
          call_aggregated_list('tickets', @ticket.display_id)
          expect(response).to have_http_status(:success)
          expect(JSON.parse(response.body)).to match_json_expression(thread_response_reconciled_body(nil))
          @ticket.collabs.find_by(group_id: 123).should be_nil
        end

        it 'test should give collaboration data when valid context id is given for ms_teams and channel entry is present in our db' do
          @collab_obj.group_id = 7839866231326665753
          @collab_obj.save
          mock_get_request(COLLAB_THREADS_URL, { realm: 'ms_teams', include: 'members,members_count,realm_channel_url,realm_thread_url' }, generate_thread_response_body.to_json, 200)
          call_aggregated_list('tickets', @ticket.display_id)
          expect(response).to have_http_status(:success)
          expect(JSON.parse(response.body)).to match_json_expression(thread_response_reconciled_body(@agent.id))
        end

        it 'test should give collaboration response as empty when got no content from collab server' do
          mock_get_request(COLLAB_THREADS_URL, { realm: 'ms_teams', include: 'members,members_count,realm_channel_url,realm_thread_url' }, "", 204)
          call_aggregated_list('tickets', @ticket.display_id)
          expect(response).to have_http_status(:no_content)
          expect(JSON.parse(response.body)).to match_json_expression(nil)
          @ticket.collabs.find_by(group_id: 123).should be_nil
        end

        it 'test should give response as returned from collab server api when got error response from collab server' do
          mock_get_request(COLLAB_THREADS_URL, { realm: 'ms_teams', include: 'members,members_count,realm_channel_url,realm_thread_url' }, { status: 'Collab not found for given context id' }.to_json, 500)
          call_aggregated_list('tickets', @ticket.display_id)
          expect(response.status).to eq(500)
          expect(JSON.parse(response.body)).to match_json_expression({ status: 'Collab not found for given context id' })
          @ticket.collabs.find_by(group_id: 123).should_not be_nil
        end

        it 'test should give forbidden response when got forbidden response from collab server' do
          mock_get_request(COLLAB_THREADS_URL, { realm: 'ms_teams', include: 'members,members_count,realm_channel_url,realm_thread_url' }, {}.to_json, 403)
          call_aggregated_list('tickets', @ticket.display_id)
          expect(response).to have_http_status(:forbidden)
          @ticket.collabs.find_by(group_id: 123).should_not be_nil
        end
      end

      context 'when collab entries is present for slack' do
        before(:each) do
          @collab_obj = Itil::Collab.new(channel: 'slack', context: @ticket, user: @agent, group_id: 123)
          @collab_obj.save
        end

        it 'test should give collaboration data when valid context id is given for slack and channel entry is not present in our db' do
          mock_get_request(COLLAB_THREADS_URL, { realm: 'slack', include: 'members,members_count,realm_channel_url,realm_thread_url' }, generate_thread_response_body.to_json, 200)
          call_aggregated_list('slack', 'tickets', @ticket.display_id)
          expect(response).to have_http_status(:success)
          expect(JSON.parse(response.body)).to match_json_expression(thread_response_reconciled_body(nil))
        end

        it 'test should give collaboration data when valid context id is given for slack and stale data is deleted in our db' do
          mock_get_request(COLLAB_THREADS_URL, { realm: 'slack', include: 'members,members_count,realm_channel_url,realm_thread_url' }, generate_thread_response_body.to_json, 200)
          call_aggregated_list('slack', 'tickets', @ticket.display_id)
          expect(response).to have_http_status(:success)
          expect(JSON.parse(response.body)).to match_json_expression(thread_response_reconciled_body(nil))
          @ticket.collabs.find_by(group_id: 123).should be_nil
        end

        it 'test should give collaboration data when valid context id is given for slack and channel entry is present in our db' do
          @collab_obj.group_id = 7839866231326665753
          @collab_obj.save
          mock_get_request(COLLAB_THREADS_URL, { realm: 'slack', include: 'members,members_count,realm_channel_url,realm_thread_url' }, generate_thread_response_body.to_json, 200)
          call_aggregated_list('slack', 'tickets', @ticket.display_id)
          expect(response).to have_http_status(:success)
          expect(JSON.parse(response.body)).to match_json_expression(thread_response_reconciled_body(@agent.id))
        end

        it 'test should give collaboration response as empty when got no content from collab server' do
          mock_get_request(COLLAB_THREADS_URL, { realm: 'slack', include: 'members,members_count,realm_channel_url,realm_thread_url' }, "", 204)
          call_aggregated_list('slack', 'tickets', @ticket.display_id)
          expect(response).to have_http_status(:no_content)
          expect(JSON.parse(response.body)).to match_json_expression(nil)
          @ticket.collabs.find_by(group_id: 123).should be_nil
        end

        it 'test should give response as returned from collab server api when got error response from collab server' do
          mock_get_request(COLLAB_THREADS_URL, { realm: 'slack', include: 'members,members_count,realm_channel_url,realm_thread_url' }, { status: 'Collab not found for given context id' }.to_json, 500)
          call_aggregated_list('slack', 'tickets', @ticket.display_id)
          expect(response.status).to eq(500)
          expect(JSON.parse(response.body)).to match_json_expression({ status: 'Collab not found for given context id' })
          @ticket.collabs.find_by(group_id: 123).should_not be_nil
        end

        it 'test should give forbidden response when got forbidden response from collab server' do
          mock_get_request(COLLAB_THREADS_URL, { realm: 'slack', include: 'members,members_count,realm_channel_url,realm_thread_url' }, {}.to_json, 403)
          call_aggregated_list('slack', 'tickets', @ticket.display_id)
          expect(response).to have_http_status(:forbidden)
          @ticket.collabs.find_by(group_id: 123).should_not be_nil
        end
      end
    end
  end

  context 'when oauth api is called' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    context 'oauth call for ms_teams' do
      it 'test should give error if bot is not installed' do
        allow_any_instance_of(Account).to receive(:msteams_app).and_return(false)
        get :oauth, params: request_params.merge!({ redirect_url: DUMMY_REDIRECT_URL, tool: 'ms_teams' })

        expect(response).to have_http_status(:bad_request)
        expect(response.body.include?(ErrorConstants::ERROR_MESSAGES[:bot_not_installed_from_admin])).to be_truthy
      end

      it 'test should give error if redirection url is not given in query params' do
        get :oauth, params: request_params.merge!({ tool: 'ms_teams' })

        expect(response).to have_http_status(:bad_request)
        expect(response.body.include?(ErrorConstants::ERROR_MESSAGES[:redirection_not_given])).to be_truthy
      end

      it 'test should redirect to given url when valid redirection url is given by admin user' do
        allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return(DUMMY_STATE)

        get :oauth, params: request_params.merge!({ redirect_url: DUMMY_REDIRECT_URL, tool: 'ms_teams' })

        expect(response).to have_http_status(:found)
        expect(response).to redirect_to(redirect_url_ms_teams)
      end

      it 'test should redirect to given url when valid redirection url is given by non-admin user' do
        allow_any_instance_of(IntegrationServices::Services::ServiceBot::MsteamsOauthUrlGenerator).to receive(:admin_user?).and_return(false)
        allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return(DUMMY_STATE)
        get :oauth, params: request_params.merge!({ redirect_url: DUMMY_REDIRECT_URL, tool: 'ms_teams' })
        expect(response).to have_http_status(:found)
        expect(response).to redirect_to(redirect_url_ms_teams)
      end
    end
    context 'oauth call for slack' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      end

      it 'test should give error if bot is not installed' do
        allow_any_instance_of(Account).to receive(:slack_app).and_return(false)
        get :oauth, params: request_params.merge!({ redirect_url: DUMMY_REDIRECT_URL, tool: 'slack' })

        expect(response).to have_http_status(:bad_request)
        expect(response.body.include?(ErrorConstants::ERROR_MESSAGES[:bot_not_installed_from_admin])).to be_truthy
      end

      it 'test should give error if redirection url is not given in query params' do
        get :oauth, params: request_params.merge!({ tool: 'slack' })

        expect(response).to have_http_status(:bad_request)
        expect(response.body.include?(ErrorConstants::ERROR_MESSAGES[:redirection_not_given])).to be_truthy
      end

      it 'test should redirect to given url when valid redirection url is given by admin user' do
        allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return(DUMMY_STATE)

        get :oauth, params: request_params.merge!({ redirect_url: DUMMY_REDIRECT_URL, tool: 'slack' })

        expect(response).to have_http_status(:found)
        expect(response).to redirect_to(redirect_url_slack)
      end

      it 'test should redirect to given url when valid redirection url is given by non-admin user' do
        allow_any_instance_of(IntegrationServices::Services::ServiceBot::SlackOauthUrlGenerator).to receive(:admin_user?).and_return(false)
        allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return(DUMMY_STATE)
        get :oauth, params: request_params.merge!({ redirect_url: DUMMY_REDIRECT_URL, tool: 'slack' })
        expect(response).to have_http_status(:found)
        expect(response).to redirect_to(redirect_url_slack)
      end
    end
  end

  context 'when agent does not have access to the ticket' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    it 'should give access denied for create collaboration for ms_teams' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      post :create_collaboration, params: request_params.merge!({ tool: 'ms_teams', context: 'tickets', context_id: @ticket.display_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should give access denied for create collaboration for slack' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      post :create_collaboration, params: request_params.merge!({ tool: 'slack', context: 'tickets', context_id: @ticket.display_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should give access denied for preview conversations' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      mock_ticket_collabs_association(@collabs_mock)
      get :view_conversations, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'tickets', context_id: @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should give access denied for create meeting' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      post :create_meeting, params: request_params.merge!({ tool: 'ms_teams', title: 'Test Meeting', context: 'tickets', context_id: @ticket.display_id, agent_ids: [1, 7], agent_emails: %w[agent1@test.com agent2@test.com] })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should give access denied for get meetings' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      get :get_meetings, params: request_params.merge!({ tool: 'ms_teams', context: 'tickets', context_id: @ticket.display_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should give access denied for remove meeting' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      mock_meeting(@meeting_mock)
      delete :remove_meeting, params: request_params.merge!({ tool: 'ms_teams', meeting_id: 1, context: 'tickets', context_id: @ticket.display_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should give access denied for conversation_summary' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      mock_ticket_collabs_association(@collabs_mock)
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      get :conversation_summary, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'tickets', context_id: @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should give access denied for remove thread for ms_teams' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      mock_ticket_collabs_association(@collabs_mock)
      delete :remove_thread, params: request_params.merge!({ tool: 'ms_teams', thread_id: 1, context: 'tickets', context_id:  @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should give access denied for remove thread for slack' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      mock_ticket_collabs_association(@collabs_mock)
      delete :remove_thread, params: request_params.merge!({ tool: 'slack', thread_id: 1, context: 'tickets', context_id: @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end
  end

  context 'when agent has access to the ticket' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    before_all do
      @collaboration_response = Faraday::Response.new(status: 200, body: {'message': 'Success'})
    end

    it 'should allow user to create collaboration for ms_teams' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      mock_ticket_collabs_association(@collabs_mock)
      allow_any_instance_of(ServiceBot::Msteams::Collaboration::CreateCollaboration).to receive(:call).and_return(@collaboration_response)
      post :create_collaboration, params: request_params.merge!({ tool: 'ms_teams', context: 'tickets', context_id: @ticket.display_id })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to create collaboration for slack' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      mock_ticket_collabs_association(@collabs_mock)
      allow_any_instance_of(ServiceBot::Slack::Collaboration::CreateCollaboration).to receive(:call).and_return(@collaboration_response)
      post :create_collaboration, params: request_params.merge!({ tool: 'slack', context: 'tickets', context_id: @ticket.display_id })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to view conversations' do
      mock_ticket_collabs_association(@collabs_mock)
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(ServiceBot::Collaboration::ViewConversations).to receive(:call).and_return(@collaboration_response)
      get :view_conversations, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'tickets', context_id: @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to initiate conversation summary' do
      mock_ticket_collabs_association(@collabs_mock)
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(ServiceBot::Collaboration::ConversationSummaryHandler).to receive(:call).and_return(@collaboration_response)
      get :conversation_summary, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'tickets', context_id: @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to create meeting' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(ServiceBot::Msteams::Collaboration::CreateMeetingWithUsers).to receive(:call).and_return(@collaboration_response)
      post :create_meeting, params: request_params.merge!({ tool: 'ms_teams', title: 'Test Meeting', context: 'tickets', context_id: @ticket.display_id,agent_ids: [1, 7], agent_emails: %w[agent1@test.com agent2@test.com] })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to get meetings list' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(ServiceBot::Collaboration::GetMeetings).to receive(:call).and_return(@collaboration_response)
      get :get_meetings, params: request_params.merge!({ tool: 'ms_teams', context: 'tickets', context_id: @ticket.display_id })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to remove meeting' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(ServiceBot::Collaboration::RemoveMeeting).to receive(:call).and_return(@collaboration_response)
      mock_meeting(@meeting_mock)
      delete :remove_meeting, params: request_params.merge!({ tool: 'ms_teams', meeting_id: 1, context: 'tickets', context_id: @ticket.display_id })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to remove thread for ms_teams' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      mock_ticket_collabs_association(@collabs_mock)
      allow_any_instance_of(ServiceBot::Collaboration::RemoveThread).to receive(:call).and_return(@collaboration_response)
      delete :remove_thread, params: request_params.merge!({ tool: 'ms_teams', thread_id: 1, context: 'tickets', context_id:  @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to remove thread for slack' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      mock_ticket_collabs_association(@collabs_mock)
      allow_any_instance_of(ServiceBot::Collaboration::RemoveThread).to receive(:call).and_return(@collaboration_response)
      delete :remove_thread, params: request_params.merge!({ tool: 'slack', thread_id: 1, context: 'tickets', context_id: @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:ok)
    end
  end

  context 'when feature is unavailable under the current plan' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    it 'should give access denied for view conversations' do
      allow_any_instance_of(Subscription).to receive(:plan_id).and_return(12)
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      mock_ticket_collabs_association(@collabs_mock)
      get :view_conversations, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'tickets', context_id: @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should give access denied for create meeting' do
      allow_any_instance_of(Subscription).to receive(:plan_id).and_return(12)
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      post :create_meeting, params: request_params.merge!({ tool: 'ms_teams', title: 'Test Meeting', context: 'tickets', context_id: @ticket.display_id,agent_ids: [1, 7], agent_emails: %w[agent1@test.com agent2@test.com] })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should give access denied for conversation summary' do
      allow_any_instance_of(Subscription).to receive(:plan_id).and_return(12)
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:collab).and_return(@collab_mock)
      get :conversation_summary, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'tickets', context_id: @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end
  end

  context 'when context item does not exist' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    it 'should return not_found if action is view conversations' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(ServiceBot::Collaboration::ViewConversations).to receive(:call).and_return(@collaboration_response)
      get :view_conversations, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'tickets', context_id: 123, group_id: 123 })
      expect(response.status).to eq(400)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('item_not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should return item_not_found if action is conversation summary' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(ServiceBot::Collaboration::ViewConversations).to receive(:call).and_return(@collaboration_response)
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      get :conversation_summary, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'tickets', context_id: 123, group_id: 123 })
      expect(response.status).to eq(400)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('item_not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should return item_not_found if action is create meeting' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      post :create_meeting, params: request_params.merge!({ tool: 'ms_teams', title: 'Test Meeting', context: 'tickets', context_id: 123,agent_ids: [1, 7], agent_emails: %w[agent1@test.com agent2@test.com] })
      expect(response.status).to eq(400)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('item_not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should return item_not_found if action is get meetings' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      get :get_meetings, params: request_params.merge!({ tool: 'ms_teams', context: 'tickets', context_id: 123 })
      expect(response.status).to eq(400)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('item_not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should return item_not_found if action is remove meeting' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      meeting_mock = instance_double('Itil::CollabMeeting', present?: true, id: 1, context: nil)
      mock_meeting(meeting_mock)
      delete :remove_meeting, params: request_params.merge!({ tool: 'ms_teams', meeting_id: 1, context: 'tickets', context_id: 123 })
      expect(response.status).to eq(400)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('item_not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should return item_not_found if action is remove thread for ms_teams' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      delete :remove_thread, params: request_params.merge!({ tool: 'ms_teams', thread_id: 1, context: 'tickets', context_id: 123, group_id: 123 })
      expect(response.status).to eq(400)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('item_not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should return item_not_found if action is remove thread for slack' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      delete :remove_thread, params: request_params.merge!({ tool: 'slack', thread_id: 1, context: 'tickets', context_id: 123, group_id: 456 })
      expect(response.status).to eq(400)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('item_not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end
  end

  context 'when collab entries does not exist' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    it 'should return not_found if action is view conversations' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      get :view_conversations, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'tickets', context_id: @ticket.display_id, group_id: 456 })
      expect(response).to have_http_status(:not_found)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should return not_found if action is conversation summary' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      get :conversation_summary, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'tickets', context_id: @ticket.display_id, group_id: 456 })
      expect(response).to have_http_status(:not_found)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should return not_found if action is remove thread for ms_teams' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      delete :remove_thread, params: request_params.merge!({ tool: 'ms_teams', thread_id: 1, context: 'tickets', context_id: @ticket.display_id, group_id: 456 })
      expect(response).to have_http_status(:not_found)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should return not_found if action is remove thread for slack' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      delete :remove_thread, params: request_params.merge!({ tool: 'slack', thread_id: 1, context: 'tickets', context_id: @ticket.display_id, group_id: 456 })
      expect(response).to have_http_status(:not_found)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end
  end

  context 'when meeting entry exists' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    it 'should return duplicate value error if action is create meeting' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:meeting).and_return(@meeting_mock)
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      post :create_meeting, params: request_params.merge!({ tool: 'ms_teams', title: 'Test Meeting', context: 'tickets', context_id: @ticket.display_id,agent_ids: [1, 7], agent_emails: %w[agent1@test.com agent2@test.com] })
      expect(response.status).to eq(409)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('duplicate_value')
      expect(response_body[:errors].first[:message]).to eq('You have reached the limit for active meetings on this ticket. Refresh this page')
    end
  end

  context 'when context type passed is invalid' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    it 'should give access denied for create collaboration for ms_teams' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      post :create_collaboration, params: request_params.merge!({ tool: 'ms_teams', context: 'change', context_id: @ticket.display_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this change. Refresh this page')
    end

    it 'should give access denied for create collaboration for slack' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      post :create_collaboration, params: request_params.merge!({ tool: 'slack', context: 'change', context_id: @ticket.display_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this change. Refresh this page')
    end

    it 'should give access denied if action is view conversations' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      get :view_conversations, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'change', context_id: @ticket.display_id, group_id: 456 })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this change. Refresh this page')
    end

    it 'should give access denied if action is conversation summary' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      get :conversation_summary, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'change', context_id: @ticket.display_id, group_id: 456 })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this change. Refresh this page')
    end

    it 'should give access denied for create meeting' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      post :create_meeting, params: request_params.merge!({ tool: 'ms_teams', title: 'Test Meeting', context: 'change', context_id: @ticket.display_id,agent_ids: [1, 7], agent_emails: %w[agent1@test.com agent2@test.com] })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this change. Refresh this page')
    end

    it 'should give access denied for get meetings' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      get :get_meetings, params: request_params.merge!({ tool: 'ms_teams', context: 'change', context_id: @ticket.display_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this change. Refresh this page')
    end

    it 'should give access denied for delete meetings' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      delete :remove_meeting, params: request_params.merge!({ tool: 'ms_teams', meeting_id: 1, context: 'change', context_id: @ticket.display_id})
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this change. Refresh this page')
    end

    it 'should give access denied for remove thread for ms_teams' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      delete :remove_thread, params: request_params.merge!({ tool: 'ms_teams', thread_id: 1, context: 'change', context_id: @ticket.display_id, group_id: 456 })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this change. Refresh this page')
    end

    it 'should give access denied for remove thread for slack' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      delete :remove_thread, params: request_params.merge!({ tool: 'slack', thread_id: 1, context: 'change', context_id: @ticket.display_id, group_id: 456 })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this change. Refresh this page')
    end
  end

  context 'when context type passed is valid' do
    before_all do
      @collaboration_response = Faraday::Response.new(status: 200, body: {'message': 'Success'})
    end
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    it 'should allow user to create collaboration for msteams tool' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      mock_ticket_collabs_association(@collabs_mock)
      allow_any_instance_of(ServiceBot::Msteams::Collaboration::CreateCollaboration).to receive(:call).and_return(@collaboration_response)
      post :create_collaboration, params: request_params.merge!({ tool: 'ms_teams', context: 'tickets', context_id: @ticket.display_id })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to create collaboration for slack tool' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      mock_ticket_collabs_association(@collabs_mock)
      allow_any_instance_of(ServiceBot::Slack::Collaboration::CreateCollaboration).to receive(:call).and_return(@collaboration_response)
      post :create_collaboration, params: request_params.merge!({ tool: 'slack', context: 'tickets', context_id: @ticket.display_id })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to view conversations' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      mock_ticket_collabs_association(@collabs_mock)
      allow_any_instance_of(ServiceBot::Collaboration::ViewConversations).to receive(:call).and_return(@collaboration_response)
      get :view_conversations, params: request_params.merge!({ thread_id: 1234, tool: 'ms_teams', context: 'tickets', context_id: @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to view conversation summary' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      mock_ticket_collabs_association(@collabs_mock)
      allow_any_instance_of(ServiceBot::Collaboration::ConversationSummaryHandler).to receive(:call).and_return(@collaboration_response)
      get :conversation_summary, params: request_params.merge!({ thread_id: 1234, tool: 'ms_teams', context: 'tickets', context_id: @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to create meeting' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(ServiceBot::Msteams::Collaboration::CreateMeetingWithUsers).to receive(:call).and_return(@collaboration_response)
      post :create_meeting, params: request_params.merge!({ tool: 'ms_teams', title: 'Test Meeting', context: 'tickets', context_id: @ticket.display_id,agent_ids: [1, 7], agent_emails: %w[agent1@test.com agent2@test.com] })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to get meetings' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(ServiceBot::Collaboration::GetMeetings).to receive(:call).and_return(@collaboration_response)
      get :get_meetings, params: request_params.merge!({ tool: 'ms_teams', context: 'tickets', context_id: @ticket.display_id })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to delete meetings' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(ServiceBot::Collaboration::RemoveMeeting).to receive(:call).and_return(@collaboration_response)
      mock_meeting(@meeting_mock)
      delete :remove_meeting, params: request_params.merge!({ tool: 'ms_teams', meeting_id: 1, context: 'tickets', context_id: @ticket.display_id})
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to remove thread for ms_teams' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      mock_ticket_collabs_association(@collabs_mock)
      allow_any_instance_of(ServiceBot::Collaboration::RemoveThread).to receive(:call).and_return(@collaboration_response)
      delete :remove_thread, params: request_params.merge!({ tool: 'ms_teams', thread_id: 1, context: 'tickets', context_id:  @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:ok)
    end

    it 'should allow user to remove thread for slack' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      mock_ticket_collabs_association(@collabs_mock)
      allow_any_instance_of(ServiceBot::Collaboration::RemoveThread).to receive(:call).and_return(@collaboration_response)
      delete :remove_thread, params: request_params.merge!({ tool: 'slack', thread_id: 1, context: 'tickets', context_id: @ticket.display_id, group_id: @collab_mock.group_id })
      expect(response).to have_http_status(:ok)
    end
  end

  context 'when meeting entry does not exists' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    it 'should return item not found error if action is remove meeting' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      delete :remove_meeting, params: request_params.merge!({ tool: 'ms_teams', meeting_id: 1, context: 'tickets', context_id: @ticket.display_id })
      expect(response.status).to eq(400)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('item_not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end
  end

  context 'when user does not have edit ticket privilege' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    it 'should return access denied error if action is remove meeting' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)
      allow_any_instance_of(User).to(receive(:privilege?).with(:edit_ticket_properties, @ticket).and_return(false))
      mock_meeting(@meeting_mock)
      delete :remove_meeting, params: request_params.merge!({ tool: 'ms_teams', meeting_id: 1, context: 'tickets', context_id: @ticket.display_id })
      expect(response).to have_http_status(:forbidden)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('access_denied')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to delete the meeting for this ticket. Refresh this page')
    end
  end

  context 'when collab entry is not present' do
    before(:each) do
      @test_collabs_mock = double('ActiveRecord::Relation', detect: nil)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    it 'should return item not found if action is view conversations' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      mock_ticket_collabs_association(@test_collabs_mock)
      get :view_conversations, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'tickets', context_id: @ticket.display_id, group_id: 123 })
      expect(response.status).to eq(400)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('item_not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should return item not found if action is conversation summary' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      mock_ticket_collabs_association(@test_collabs_mock)
      get :conversation_summary, params: request_params.merge!({ thread_id: 1234, tool: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL, context: 'tickets', context_id: @ticket.display_id, group_id: 123 })
      expect(response.status).to eq(400)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('item_not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should return item not found error if action is remove thread for ms_teams' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      mock_ticket_collabs_association(@test_collabs_mock)
      delete :remove_thread, params: request_params.merge!({ tool: 'ms_teams', thread_id: 1, context: 'tickets', context_id:  @ticket.display_id, group_id: 123 })
      expect(response.status).to eq(400)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('item_not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should return item not found error if action is remove thread for slack' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      mock_ticket_collabs_association(@test_collabs_mock)
      delete :remove_thread, params: request_params.merge!({ tool: 'slack', thread_id: 1, context: 'tickets', context_id:  @ticket.display_id, group_id: 456 })
      expect(response.status).to eq(400)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('item_not_found')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end
  end

  describe 'when remove thread api is called' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    context 'esm cases with multiworkspace' do
      before_all do

        @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
        @secondary_workspace = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:hr]})
        @primary_ws.make_current
        agent_role = @account.roles.find_by(name: 'IT Agent')
        admin_role = @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)
        @test_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role.id }] }, { workspace_id: @secondary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: agent_role.id }] } ])
        @collaboration_response = Faraday::Response.new(status: 200, body: {'message': 'Success'})
      end

      it 'should allow user to remove thread when user is an admin in ticket workspace and also not an initiator of the thread for ms_teams' do
        begin
          allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
          allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)

          allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
          test_ticket = create_ticket({subject: 'Test ticket', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @test_agent.id, workspace_id: @primary_ws.display_id})
          collab_obj = Itil::Collab.new(context: test_ticket, user: @agent, group_id: 123)
          collab_obj.save
          login_as(@test_agent)
          allow_any_instance_of(ServiceBot::Collaboration::RemoveThread).to receive(:call).and_return(@collaboration_response)
          delete :remove_thread, params: request_params.merge!({ tool: 'ms_teams', thread_id: 1, context: 'tickets', context_id: test_ticket.display_id, group_id: collab_obj.group_id })
          expect(response).to have_http_status(:ok)
        ensure
          test_ticket.destroy
          collab_obj.destroy
        end
      end

      it 'should allow user to remove thread when user is an admin in ticket workspace and also not an initiator of the thread for slack' do
        begin
          allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
          allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)
          allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)

          allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
          test_ticket = create_ticket({subject: 'Test ticket', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @test_agent.id, workspace_id: @primary_ws.display_id})
          collab_obj = Itil::Collab.new(context: test_ticket, user: @agent, group_id: 123)
          collab_obj.save
          login_as(@test_agent)
          allow_any_instance_of(ServiceBot::Collaboration::RemoveThread).to receive(:call).and_return(@collaboration_response)
          delete :remove_thread, params: request_params.merge!({ tool: 'slack', thread_id: 1, context: 'tickets', context_id: test_ticket.display_id, group_id: collab_obj.group_id })
          expect(response).to have_http_status(:ok)
        ensure
          test_ticket.destroy
          collab_obj.destroy
        end
      end
    end

    context 'esm cases with single workspace' do
      before_all do

        @account.clear_workspaces_from_cache
        @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
        @primary_ws.make_current
        admin_role = @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)
        @test_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role.id }] } ])
        @collaboration_response = Faraday::Response.new(status: 200, body: {'message': 'Success'})
      end

      it 'should allow user to remove thread when user is an admin in workspace but ticket is not associated to any workspace and also not an initiator of the thread for ms_teams' do
        allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
        allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)

        allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(nil)
        test_collab_mock = instance_double('Itil::Collab', present?: true, group_id: 123, created_by: 678)
        test_collabs_mock = double('ActiveRecord::Relation', detect: test_collab_mock)
        mock_ticket_collabs_association(test_collabs_mock)
        login_as(@test_agent)
        allow_any_instance_of(ServiceBot::Collaboration::RemoveThread).to receive(:call).and_return(@collaboration_response)
        expect(Workspace).to receive(:reset_current).never
        delete :remove_thread, params: request_params.merge!({ tool: 'ms_teams', thread_id: 1, context: 'tickets', context_id: @ticket.display_id, group_id: test_collab_mock.group_id })
        expect(response).to have_http_status(:ok)
      end

      it 'should allow user to remove thread when user is an admin in workspace but ticket is not associated to any workspace and also not an initiator of the thread for slack' do
        allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
        allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)

        allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(nil)
        test_collab_mock = instance_double('Itil::Collab', present?: true, group_id: 123, created_by: 678)
        test_collabs_mock = double('ActiveRecord::Relation', detect: test_collab_mock)
        mock_ticket_collabs_association(test_collabs_mock)
        login_as(@test_agent)
        allow_any_instance_of(ServiceBot::Collaboration::RemoveThread).to receive(:call).and_return(@collaboration_response)
        expect(Workspace).to receive(:reset_current).never
        delete :remove_thread, params: request_params.merge!({ tool: 'slack', thread_id: 1, context: 'tickets', context_id: @ticket.display_id, group_id: test_collab_mock.group_id })
        expect(response).to have_http_status(:ok)
      end
    end
  end

  context 'when allow channel creation config is added' do
    before_all do
      @collaboration_response = Faraday::Response.new(status: 200, body: {'message': 'Success'})
    end
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    it 'should not allow user to create channels if import and meeting flag is enabled but allow channel creation toogle is disabled' do
      Config.collaboration = { ms_teams: { enabled: true, allow_channel_creation: false }, slack: { enabled: true } }
      post :create_group, params: request_params.merge!({ realm_channel_name: 'my channel', description: 'my description', realm_team_id: 2134, tool: 'ms_teams', context: 'tickets' })
      expect(response.status).to eq(400)
      response_body = JSON.parse(response.body).with_indifferent_access
      expect(response_body[:errors].first[:code]).to eq('not_allowed')
      expect(response_body[:errors].first[:message]).to eq('You are not allowed to perform this action on this ticket. Refresh this page')
    end

    it 'should allow user to create channels if import and meeting flag is enabled and allow channel creation toggle is enabled' do
      Config.collaboration = { ms_teams: { enabled: true, allow_channel_creation: true }, slack: { enabled: true } }
      allow_any_instance_of(ServiceBot::Msteams::Collaboration::CreateGroup).to receive(:call).and_return(@collaboration_response)
      post :create_group, params: request_params.merge!({ realm_channel_name: 'my channel', description: 'my description', realm_team_id: 2134, tool: 'ms_teams', context: 'tickets' })
      expect(response).to have_http_status(:ok)
    end
  end

  context 'when business change agent tries to access collaboration APIs' do
    it 'should return a response with status 200' do
      business_agent = add_test_agent(@account, role: Role.where(name:['IT Agent', 'SD Agent']).first.id, license_type: Agent.license_types['business_agent'])
      dummy_ticket = create_ticket({subject: 'Test ticket for collab', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: business_agent.id})
      log_in(business_agent)
      stub_business_agent_addon_spec
      allow_any_instance_of(User).to receive(:business_team_addon_agent?).and_return(true)
      allow_any_instance_of(ServiceBot::Collaboration::GetThreads).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {'message': 'Success'}))
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:msteams_app).and_return(true)
      get :aggregated_list, params: request_params.merge!({ tool: 'ms_teams', context: 'tickets', context_id: dummy_ticket.display_id })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end
  end

  private

  OAUTH_URI = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/ypages/v1/users/-"
  COLLAB_THREADS_URL = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/threads"
  DUMMY_STATE = 1
  DUMMY_REDIRECT_URL = 'dummy_redirection_url'

  def call_aggregated_list(tool = 'ms_teams', context, context_id)
    get :aggregated_list, params: request_params.merge!({ tool: tool, context: context, context_id: context_id })
  end

  def mock_ticket_collabs_association(return_value)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:collabs).and_return(return_value)
  end

  def mock_meeting(return_value)
    allow(Itil::CollabMeeting).to receive(:find_by).and_return(return_value)
  end

  def mock_get_request(url, query_params, response_json, status)
    stub_request(:get, url)
      .with(query: query_params)
      .to_return(body: response_json, status: status, headers: { 'Content-Type': 'application/json' })
  end

  def generate_oauth_response_body(status, version)
    { 'data': { 'item': { 'realms': { 'ms_teams': { 'status': status, 'version': version } } } } }
  end

  def generate_thread_response_body
    { data: { items: [{
                        id: '4000114068',
                        members: { count: '2',
                                   items: [
                                     {
                                       user_realm_id: '2b8bbe61-1fa4-4b78-86fb-fd2b790a8e7f',
                                       member_user_realm_name: 'Abhinav setty'
                                     },
                                     {
                                       user_realm_id: 'f7508159-61d2-4fce-b3fa-41ca96dd53cd',
                                       member_user_realm_name: 'Alex Wilber Wilber'
                                     }
                                   ] },
                        conversation: {
                          id: '26181078',
                          group_id: '7839866231326665753',
                          realm_channel_name: 'Digital Assets Web',
                          realm_channel_url: 'https://teams.microsoft.com/l/channel/19:aca3f9d3bca0448088f87400807c5fdb@thread.tacv2/General-1?groupId=882096b3-6c82-415a-bc76-7943340d5b3e&tenantId=2e3759b1-5ffc-446c-8457-cd0c08ab8846&allowXTenantAccess=False'
                        },
                        realm_thread_url: 'https://teams.microsoft.com/l/message/19:aca3f9d3bca0448088f87400807c5fdb@thread.tacv2/1677608087249?groupId=882096b3-6c82-415a-bc76-7943340d5b3e&tenantId=2e3759b1-5ffc-446c-8457-cd0c08ab8846&createdTime=1677608087249&parentMessageId=1677608087249'
                      }
    ]
    }
    }
  end

  def thread_response_reconciled_body(initiator)
    { data: { items: [{
                        id: '4000114068',
                        members: { count: '2',
                                   items: [
                                     {
                                       user_realm_id: '2b8bbe61-1fa4-4b78-86fb-fd2b790a8e7f',
                                       member_user_realm_name: 'Abhinav setty'
                                     },
                                     {
                                       user_realm_id: 'f7508159-61d2-4fce-b3fa-41ca96dd53cd',
                                       member_user_realm_name: 'Alex Wilber Wilber'
                                     }
                                   ] },
                        conversation: {
                          id: '26181078',
                          group_id: '7839866231326665753',
                          realm_channel_name: 'Digital Assets Web',
                          realm_channel_url: 'https://teams.microsoft.com/l/channel/19:aca3f9d3bca0448088f87400807c5fdb@thread.tacv2/General-1?groupId=882096b3-6c82-415a-bc76-7943340d5b3e&tenantId=2e3759b1-5ffc-446c-8457-cd0c08ab8846&allowXTenantAccess=False'
                        },
                        realm_thread_url: 'https://teams.microsoft.com/l/message/19:aca3f9d3bca0448088f87400807c5fdb@thread.tacv2/1677608087249?groupId=882096b3-6c82-415a-bc76-7943340d5b3e&tenantId=2e3759b1-5ffc-446c-8457-cd0c08ab8846&createdTime=1677608087249&parentMessageId=1677608087249',
                        initiator: initiator
                      }
    ]
    }
    }
  end

  def stubbed?(object, method)
    RSpec::Mocks.space.any_instance_recorder_for(object).already_observing?(method)
  end

  def redirect_url_ms_teams
    "#{SERVICE_BOT_CONFIG[:msteams][:oauth_url]}?client_id=#{ms_teams_client_id}&response_type=code&redirect_uri=#{redirect_uri}&response_mode=query&scope=#{ms_teams_scope}&state=#{DUMMY_STATE}"
  end

  def redirect_url_slack
    "#{SERVICE_BOT_CONFIG[:slack][:oauth_url]}?scope=#{slack_scope}&client_id=#{slack_client_id}&state=#{DUMMY_STATE}"
  end

  def ms_teams_scope
    SERVICE_BOT_CONFIG[:msteams][:scope]
  end

  def slack_scope
    SERVICE_BOT_CONFIG[:slack][:scope_v3]
  end

  def redirect_uri
    "#{SERVICE_BOT_CONFIG[:msteams][:redirect_uri]}/#{SERVICE_BOT_CONFIG[:msteams][:app_id]}"
  end

  def ms_teams_client_id
    SERVICE_BOT_CONFIG[:msteams][:client_id]
  end

  def slack_client_id
    SERVICE_BOT_CONFIG[:slack][:client_id]
  end
end
