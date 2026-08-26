# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Msteams::Approval::FetchApproval do
  include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ChangeHelper
  include ::Itil::ApprovalsMicroserviceHelper

  let(:obj) { described_class }
  before { @agent.make_current }
  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  def payload(approval_id)
    { "event" => "INTERACTION", "app_users" => [{ "profile" => { "profile_unique_id" => User.current.email, "external_user_id" => "d220e5d4-f0fd-4ad6-92f7-628c59b4c57d" }, "user_id" => "7839866231327296542" }], "client" => { "account_id" => Account.current.id, "channel_id" => "7839866231326602682", "organisation_id" => "460350611790661229" }, "channel_type" => "MS_TEAMS", "action_block" => { "payload_type" => "submit", "scope" => "personal", "action_id" => "message", "payload" => { "type" => "message", "timestamp" => "2023-05-05T10:17:18.332Z", "localTimestamp" => "2023-05-05T10:17:18.332Z", "id" => "f:019f8f15-c868-9251-0e36-51c0f95cd0f2", "channelId" => "msteams", "serviceUrl" => "https://smba.trafficmanager.net/amer/", "from" => { "id" => "29:1qpYmJ9T7Ra25B5u4ugkvcOJXleQqapWLh95911Hcll5Tm1_ZBVQeh1E8hsErU_vmIRavTITaMnfUahKfZM89Kg", "name" => "Rehaan  Haider", "aadObjectId" => "d220e5d4-f0fd-4ad6-92f7-628c59b4c57d" }, "conversation" => { "conversationType" => "personal", "tenantId" => "abe92291-f109-4e88-9d54-2259bb87bd6c", "id" => "a:1tRCPZ5V4_F74fXDMNDufUJa6aC2cg7jZX5YQ0zbvnBf2MQt4RsNUH9P5xZwpeC1briHUxRLuAxCWIXcO-zr70LC8_mBorhCKXesN2G_zcBlS6Nol3cBwgjBTRDJadNw6" }, "recipient" => { "id" => "125", "name" => "Freshttl Bot" }, "entities" => [{ "locale" => "en-US", "country" => "US", "platform" => "Mac", "timezone" => "Asia/Calcutta", "type" => "clientInfo" }], "channelData" => { "tenant" => { "id" => "abe92291-f109-4e88-9d54-2259bb87bd6c" }, "source" => { "name" => "message" }, "legacy" => { "replyToId" => "1:1II2YGNK_grEKTpDZM5wHVNsbV2fm8vbqwKfrUxGcnNE" } }, "replyToId" => "1683278778667", "value" => { "action_id" => "FS_SERVICE_BOT_MSTEAMS_FETCH_APPROVAL", "approval_id" => approval_id }, "locale" => "en-US", "localTimezone" => "Asia/Calcutta", "product" => "FRESHSERVICE", "isAction" => true, "rawTimestamp" => "2023-05-05T10:17:18.332Z", "rawLocalTimestamp" => "2023-05-05T15:47:18.332+05:30", "callerId" => "urn:botframework:azure" } }, "received_at" => 1683281838990, "request_id" => "04324620-eb2e-11ed-91f8-479c200783fb", "version" => "channel", "id" => "msteams" }.with_indifferent_access
  end

  context 'when approval is valid' do
    it 'calls approval notification handler' do
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      approval = create_service_request_approval(approvable: ticket, member_id: User.current.id)
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      expect_any_instance_of(ServiceBot::Msteams::Notifications::ApprovalNotification).to receive(:call).once
      obj.new(params: payload(approval.id)).call
    end
  end

  context 'when approval is invalid' do
    it 'calls approval notification handler' do
      requester = add_new_user(@account)
      requester.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      approval = create_service_request_approval(approvable: ticket, member_id: add_new_user(@account).id)
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      expect_any_instance_of(ServiceBot::Msteams::Notifications::ApprovalNotification).to receive(:call).never
      obj.new(params: payload(approval.id)).call
    end

    context "approval is archived " do
      it 'calls approval notification handler' do
        @agent.make_current
        approval = Itil::Approval.new
        approval.member_id = @agent.id
        approval.approvable_type = 'Helpdesk::ArchivedDB::Ticket'.freeze
        approval.save
        fetch_approval = obj.new(params: payload(approval.id))
        fetch_approval.call
        expect(fetch_approval.send(:invalid_access_payload)[:body]['MS_TEAMS']['text']).to eq(I18n.t('answer_bot.cant_perform_action_on_archived_ticket'))
      end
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
      :FilterSingleApproval
    end

    before_all do
      @agent.make_current
      Thread.current[:http_user_agent] = 'test user agent'
      @ticket = create_ticket(ticket_type: 'Service Request')
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
    end

    it 'calls approval notification handler when approval is valid' do
      base_resp = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, user_id: @agent.id, member_id: @agent.id} )
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      expect_any_instance_of(ServiceBot::Msteams::Notifications::ApprovalNotification).to receive(:call).once
      obj.new(params: payload(base_resp[:id])).call
    end

    it 'should not calls approval notification handler when approval is archived' do
      base_resp = scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approvable_type: 'Helpdesk::ArchivedDB::Ticket', member_id: @agent.id } )
      mocked_response_hash = scoped_single_approval_response(response: base_resp)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      expect_any_instance_of(ServiceBot::Msteams::Notifications::ApprovalNotification).to receive(:call).never
      obj.new(params: payload(base_resp[:id])).call
    end

    it 'should not calls approval notification handler when approval is nil' do
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      expect_any_instance_of(ServiceBot::Msteams::Notifications::ApprovalNotification).to receive(:call).never
      obj.new(params: payload(nil)).call
    end
  end
end
