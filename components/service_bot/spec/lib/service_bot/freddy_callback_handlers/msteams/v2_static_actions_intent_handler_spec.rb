# frozen_string_literal: true

require 'spec_helper'
require_relative 'static_actions_intent_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2StaticActionsIntentHandler do
  include StaticActionsIntentPayloadHelper
  include ::Itil::ApprovalsMicroserviceHelper

  let(:obj) { described_class }
  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  context 'when action is show_specific_ticket' do
    it 'calls ShowSpecificTicket handler' do
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket).to receive(:call).once
      @agent.make_current
      obj.new(params: payload(action: 'show_specific_ticket')).call
    end
  end

  describe 'when action is show_my_approvals' do

    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    def rpc_name
      :FilterMultipleApproval
    end

    it 'calls ShowMyApprovals handler' do
      @agent.make_current
      Thread.current[:http_user_agent] = 'test user agent'
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowMyApprovals).to receive(:call).once
      approvals_list = [ scoped_approvals_microservice_base_response(options: { member_id: @agent.id, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]}) ]
      mocked_response_hash = scoped_approvals_microservice_list_response(list_response: approvals_list)
      GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      obj.new(params: payload(action: 'show_my_approvals')).call
    end
  end
end
