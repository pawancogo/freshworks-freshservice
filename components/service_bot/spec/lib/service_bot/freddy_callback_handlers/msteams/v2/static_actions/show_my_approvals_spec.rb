# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowMyApprovals do
  include TicketHelper
  include Itil::ApprovalHelper
  include ::Itil::ApprovalsMicroserviceHelper

  let(:obj) { described_class }
  before { @agent.make_current }
  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  def payload
    {
      "channel_context": {
        "user_email": User.current.email,
        "account_id": Account.current.id,
        "request_id": "1234",
        "portal_id": 4,
        "fs_request_id": "12345",
        "user_id": User.current.id,
        "event_type": "message_received",
        "scope": "DM",
        "channel_type": "MS_TEAMS",
        "channel_id": '1234',
        "intent_preferences": {
          "solution_articles_enabled": true,
          "service_items_enabled": true
        }
      }
    }
  end

  def expected_pending_approvals_empty_response
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "MESSAGE", "text" => "You are all caught up" } }, realm: "ms_teams", user_email: User.current.email, act_as: "bot" }
  end

  def expected_approval_list_response(approval)
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" }, "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Sure, #{User.current.first_name(strip: true)}. Let me list out the requests awaiting your approval", "wrap" => true, "weight" => "Bolder", "spacing" => "None" }], "style" => "emphasis", "bleed" => true }, { "type" => "Container", "spacing" => "ExtraLarge", "id" => "container_0", "items" => [{ "type" => "ColumnSet", "columns" => [{ "type" => "Column", "width" => 8, "items" => [{ "type" => "Image", "url" => "https://localhost.freshgenie.com/images/virtual-agent/tickets.png", "altText" => "Ticket", "size" => "Small", "horizontalAlignment" => "Center" }] }, { "type" => "Column", "width" => 92, "items" => [{ "type" => "TextBlock", "text" => "**[#{approval.approvable.human_display_id}]**", "size" => "Medium" }, { "type" => "TextBlock", "text" => "Sample", "wrap" => true, "maxLines" => 2, "spacing" => "None" }] }], "verticalContentAlignment" => "Center" }], "selectAction" => { "type" => "Action.Submit", "style" => "default", "data" => { "msteams" => { "type" => "messageBack", "displayText" => "Get approval detail for (#{approval.approvable.human_display_id})" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_FETCH_APPROVAL", "approval_id" => approval.id } } }] } } }, realm: "ms_teams", user_email: User.current.email, act_as: "bot" }
  end

  context 'when assigned approvals are not present' do
    it 'post no pending approvals message card' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      show_my_approvals = obj.new(params: payload)
      expect(show_my_approvals.send(:message_payload)).to eq(expected_pending_approvals_empty_response)
      show_my_approvals.call
    end
  end

  context 'when pending approvals are present' do
    it 'post approval list' do
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request', subject: 'Sample')
      approval = create_service_request_approval(approvable: ticket, member_id: User.current.id)
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      show_my_approvals = obj.new(params: payload)
      expect(show_my_approvals.send(:approvals_payload)).to eq(expected_approval_list_response(approval))
      show_my_approvals.call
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
      @ticket = create_ticket(ticket_type: 'Service Request', subject: 'Sample')
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
    end

    it 'post approval list when pending approvals are present' do
      approvals_list = [ scoped_approvals_microservice_base_response(options: { approvable_id: @ticket.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], member_id: @agent.id}) ]
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      show_my_approvals = obj.new(params: payload)
      approval = ::Approval::Record::Base.call(response: approvals_list.first)
      expect(show_my_approvals.send(:approvals_payload)).to eq(expected_approval_list_response(approval))
      show_my_approvals.call
    end

    it 'post no pending approvals message card when assigned approvals are not present' do
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: {})
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      show_my_approvals = obj.new(params: payload)
      expect(show_my_approvals.send(:message_payload)).to eq(expected_pending_approvals_empty_response)
      show_my_approvals.call
    end

    describe '#message_payload' do
      let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
      subject(:handler) { described_class.new(params: params) }

      context 'when mee_msteams_streaming? is true' do
        before do
          allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
          allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
        end

        it 'calls dm_or_streaming_payload and returns its result' do
          expect(handler.send(:message_payload)).to eq(:streaming_payload_result)
        end
      end

      context 'when mee_msteams_streaming? is false' do
        before do
          allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
          allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
        end

        it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
          expect(handler.send(:message_payload)).to eq(:dm_payload_result)
        end
      end
    end

    describe '#approvals_payload' do
      let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
      subject(:handler) { described_class.new(params: params) }

      before do
        allow(handler).to receive(:template_values).and_return({ some_key: 'some_value' })
      end

      context 'when mee_msteams_streaming? is true' do
        before do
          allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
          allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
        end

        it 'calls dm_or_streaming_payload and returns its result' do
          expect(handler.send(:approvals_payload)).to eq(:streaming_payload_result)
        end
      end

      context 'when mee_msteams_streaming? is false' do
        before do
          allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
          allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
        end

        it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
          expect(handler.send(:approvals_payload)).to eq(:dm_payload_result)
        end
      end
    end
  end
end
