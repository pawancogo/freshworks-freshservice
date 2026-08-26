# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Intents::StaticActionsIntent do
  include ::Itil::ApprovalsMicroserviceHelper
  include TicketHelper

  def payload(action)
    {
      intent_meta: {'action_class' => 'fservice_requester_actions', 'action' => action},
      message: nil,
      freddy_trace_id: '9b4f6937-1081-4338-819b-5da9aa17991b',
      query: 'raise a ticket'
    }.with_indifferent_access
  end

  def show_my_tickets_params
    {
      intent_meta: {'action_class' => 'fservice_requester_actions', 'action' => 'show_my_tickets'},
      message: nil,
      freddy_trace_id: '9b4f6937-1081-4338-819b-5da9aa17991b',
      query: 'raise a ticket'
    }.with_indifferent_access
  end

  before { @agent.make_current }
  describe '#static_actions' do
    it 'responds with response object for mocked text message static action' do
      @agent.make_current
      params = payload('report_incident')
      params['intent_meta']['arguments'] = {'message' => 'This is text message'}
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(params).build_response
      expect(static_intent.instance_variable_get(:@message)).to eq('This is text message')
      expect(static_intent.instance_variable_get(:@values).keys).to match_array(%i(show_button feedback_meta raise_a_ticket))
    end

    it 'responds with response object for raise a ticket static action' do
      @agent.make_current
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(payload('report_incident')).build_response
      expect(static_intent.instance_variable_get(:@message)).to eq(I18n.t('answer_bot.report_incident_default'))
      expect(static_intent.instance_variable_get(:@values).keys).to match_array(%i(show_button feedback_meta raise_a_ticket))
      expect(static_intent.instance_variable_get(:@values)[:feedback_meta].keys).to match_array(%i(account_id trace_id is_helpful query_text keyword_query))
    end

    it 'responds with response object for show my tickets action for customer' do
      @agent.make_current
      allow_any_instance_of(User).to(receive(:agent?).and_return(false))
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(show_my_tickets_params).build_response
      expect(static_intent.instance_variable_get(:@message)).to eq(I18n.t('answer_bot.no_ticket_to_list'))
    end

    it 'responds with response object for filter my ticket action for customer' do
      @agent.make_current
      allow_any_instance_of(User).to(receive(:agent?).and_return(false))
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(payload('filter_my_tickets')).build_response
      expect(static_intent.instance_variable_get(:@message)).to eq(I18n.t('answer_bot.select_filter'))
    end

    it 'responds with response object for filter my ticket when user does not have privilege' do
      @agent.make_current
      allow_any_instance_of(User).to(receive(:agent?).and_return(true))
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(payload('filter_my_tickets')).build_response
      expect(static_intent.instance_variable_get(:@message)).to eq(I18n.t('answer_bot.select_filter'))
    end

    it 'responds with response object for filter my ticket action when agent is present' do
      @agent.make_current
      allow_any_instance_of(User).to(receive(:agent?).and_return(true))
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(payload('filter_my_tickets')).build_response
      expect(static_intent.instance_variable_get(:@message)).to_not eql(I18n.t('answer_bot.do_not_have_privilege'))
    end

    it 'responds with response object for show pending tickets action for customers' do
      @agent.make_current
      allow_any_instance_of(User).to(receive(:agent?).and_return(true))
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(payload('show_my_pending_tickets')).build_response
      expect(static_intent.instance_variable_get(:@message)).to eq(I18n.t('answer_bot.default_text'))
    end

    it 'responds with response object when specific ticket not found' do
      @agent.make_current
      allow_any_instance_of(User).to(receive(:agent?).and_return(true))
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(payload('show_specific_ticket')).build_response
      expect(static_intent.instance_variable_get(:@message)).to eq(I18n.t('answer_bot.ticket_not_found'))
    end

    it 'show approvals should be true for all plans' do
      @agent.make_current
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(payload('educate_user')).build_response
      expect(static_intent.instance_variable_get(:@values)[:meta][:show_approvals]).to be_truthy
    end

    it 'responds with response object for show my approvals action for agent' do
      @agent.make_current
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(payload('show_my_approvals')).build_response
      expect(static_intent.instance_variable_get(:@message)).to eq(I18n.t('answer_bot.all_caught_up'))
    end
  end

  context "when user locale is set" do
    it "translates report_incident template in respective user language" do
      @agent.make_current
      I18n.locale = "de"
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(payload('report_incident')).build_response
      expect(static_intent.instance_variable_get(:@message)).to eq("Sie wollen anscheinend ein Ticket einstellen")
    ensure
      I18n.locale = I18n.default_locale
    end

    it "translate greeting_with_educate_user in respective user language" do
      @agent.make_current
      I18n.locale = "de"
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(payload('greeting_with_educate_user')).build_response
      expect(static_intent.instance_variable_get(:@message)).to eq("Hallo, wie kann ich Ihnen helfen?")
    ensure
      I18n.locale = I18n.default_locale
    end

    it "translate show_my_closed_tickets in respective user language" do
      @agent.make_current
      I18n.locale = "de"
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(payload('show_my_closed_tickets')).build_response
      expect(static_intent.instance_variable_get(:@translations)[:agent_option_message]).to eq(I18n.t('answer_bot.templates.agent_option_message', query_info: 'resolved', locale: :de))
    ensure
      I18n.locale = I18n.default_locale
    end
  end

  describe '#Approvals microservice cases' do

    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    def rpc_name
      :FilterMultipleApproval
    end

    before_all do
      @agent.make_current
      Thread.current[:http_user_agent] = 'test user agent'
      @ticket = create_ticket(ticket_type: 'Service Request')
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
    end

    it 'should not responds with approval list when pending approvals are not present' do
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: {})
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(payload('show_my_approvals')).build_response
      expect(static_intent.instance_variable_get(:@message)).to eq(I18n.t('answer_bot.all_caught_up'))
    end

    it 'post approval list when pending approvals are present' do
      approvals_list = [ scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], member_id: @agent.id}) ]
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      static_intent = ServiceBot::Intents::StaticActionsIntent.new(payload('show_my_approvals')).build_response
      expect(static_intent.instance_variable_get(:@values)[:meta][:approvals_count]).to eq(1)
    end
  end
end
