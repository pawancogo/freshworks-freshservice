# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::GreetingWithEducateUser::Dm do

  let(:greeting_with_educate_user) { described_class }

  before do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end

  context 'when action is greeting_with_educate_user' do
    it 'calls post template in channel' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      greeting_with_educate_user.new(params: { channel_context: { channel_type: 'ms_teams' } }).call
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
