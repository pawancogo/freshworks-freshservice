# frozen_string_literal: true

require 'spec_helper'
require_relative '../../static_actions_intent_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ReportIncident do
  include StaticActionsIntentPayloadHelper

  let(:report_incident) { described_class }

  before do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end

  context 'when action is report_incident' do
    it 'calls and  post template' do
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      report_incident.new(params: { channel_context: { channel_type: 'ms_teams' } }).call
    end

    it 'calls post template in channel' do
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      report_incident.new(params: { channel_context: { channel_type: 'ms_teams', scope: 'GROUP' } }).call
    end
  end

  context 'when pre filled incident forms feature is enabled' do
    it 'pre fills the ticket form in the modal' do
      allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(true)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      expect(ServiceBot::Freddy::ConvSummary).to receive(:new).once.and_call_original
      report_incident.new(params: { channel_context: { channel_type: 'ms_teams' } }).call
    end
  end

  describe '#payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123', scope: 'DM' }, query_text: 'some_query', channel_unique_id: 'channel-123', conversation_id: 'conv-123' }.with_indifferent_access }
    subject(:handler) { described_class.new(params: params) }

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:payload)).to eq(:dm_payload_result)
      end
    end
  end
end
