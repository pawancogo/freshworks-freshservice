# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../static_actions_intent_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::EducateUser::Dm do
  include StaticActionsIntentPayloadHelper

  let(:educate_user_dm) { described_class }

  before { @agent.make_current }
  context 'when action is educate user and user is admin' do
    it 'return messages for admin' do
      @agent.make_current
      static_action = educate_user_dm.new(params: payload(action: 'educate_user', scope: 'DM'))
      static_action.call
      expect(static_action.send(:template_values)).to eq([:greeting_message, :suggestions_message])
    end
  end

  describe '#payload' do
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
