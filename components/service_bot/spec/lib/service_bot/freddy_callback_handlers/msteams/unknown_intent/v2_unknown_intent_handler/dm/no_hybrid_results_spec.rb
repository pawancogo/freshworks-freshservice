# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../unknown_intent_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm::NoHybridResults do
  include UnknownIntentParamsHelpers

  context 'when intent type is hybrid' do
    it 'no results are left after acl in dm scope' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
      response_not_found = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::V2UnknownIntentHandler::Dm::NoHybridResults.new(params: payload(intent: 'hybrid', nlu_intent: 'keyword'), scope: 'DM')
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      response_not_found.call
      unknown_intent_values = response_not_found.send(:values)
      expect(unknown_intent_values.keys).to eq(%i(feedback_meta feedback_controls message))
      expect(unknown_intent_values.dig(:message)).to eq(I18n.t('answer_bot.templates.no_relevant_results_found_message', result: 'items'))
    end
  end

  describe '#results_not_found_dm_payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
    let(:scope) { { scope: 'DM' } }
    subject(:handler) { described_class.new(params: params, scope: scope) }

    before do
      allow(handler).to receive(:values).and_return({ message: 'message' })
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:results_not_found_dm_payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:results_not_found_dm_payload)).to eq(:dm_payload_result)
      end
    end
  end
end
