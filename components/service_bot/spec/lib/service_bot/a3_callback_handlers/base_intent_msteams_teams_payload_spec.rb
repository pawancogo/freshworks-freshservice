# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::FeedbackIntent, type: :unit do
  let(:intent_class) { described_class }

  let(:account) { instance_double(Account, id: 7, mee_msteams_streaming?: false) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(instance_double(User, id: 2, agent?: true, privilege?: true))
  end

  describe '#feedback_payload' do
    let(:factory_result) do
      instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        teams_channel_payload: { kind: :channel },
        teams_dm_payload: { kind: :dm },
        teams_streaming_payload: { kind: :stream }
      )
    end

    before do
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory_result)
    end

    context 'FeedbackIntent::Group' do
      let(:intent_class) { described_class::Group }

      it 'uses teams_channel_payload when group_scope?' do
        params = {
          metadata: { channel_context: { scope: 'GROUP', channel_type: 'ms_teams', group_id: '1' } },
          channel_context: { scope: 'GROUP', channel_type: 'ms_teams', group_id: '1' }
        }.with_indifferent_access

        out = intent_class.new(params: params).send(:feedback_payload)
        expect(out[:kind]).to eq(:channel)
      end

      it 'uses teams_dm_payload when group_scope? and VA context switch key exists' do
        switch_key = ServiceBot.va_scope_switch_ref_id('grp-thread-1')
        allow(BaseRedis).to receive(:key_exists?).with(switch_key).and_return(true)

        params = {
          metadata: {
            channel_context: {
              scope: 'GROUP',
              channel_type: 'ms_teams',
              group_id: '1',
              conversation_id: 'grp-thread-1'
            }
          },
          channel_context: { scope: 'GROUP', channel_type: 'ms_teams', group_id: '1', conversation_id: 'grp-thread-1' }
        }.with_indifferent_access

        out = intent_class.new(params: params).send(:feedback_payload)
        expect(out[:kind]).to eq(:dm)
      end
    end

    context 'FeedbackIntent::V2DmHandler' do
      let(:intent_class) { described_class::V2DmHandler }

      it 'uses teams_streaming_payload when DM and a valid stream entity id exists' do
        allow(account).to receive(:mee_msteams_streaming?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return('sid-1')
        allow(BaseRedis).to receive(:remove_key)

        params = {
          metadata: { channel_context: { scope: 'DM', channel_type: 'ms_teams', fs_request_id: 'fs-9' } },
          channel_context: { scope: 'DM', channel_type: 'ms_teams', fs_request_id: 'fs-9' }
        }.with_indifferent_access

        out = intent_class.new(params: params).send(:feedback_payload)
        expect(out[:kind]).to eq(:stream)
      end

      it 'uses teams_dm_payload when DM but no stream id in redis' do
        allow(account).to receive(:mee_msteams_streaming?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return(nil)

        params = {
          metadata: { channel_context: { scope: 'DM', channel_type: 'ms_teams', fs_request_id: 'fs-9' } },
          channel_context: { scope: 'DM', channel_type: 'ms_teams', fs_request_id: 'fs-9' }
        }.with_indifferent_access

        out = intent_class.new(params: params).send(:feedback_payload)
        expect(out[:kind]).to eq(:dm)
      end

      it 'uses teams_dm_payload when DM and no fs_request_id (no stream lookup)' do
        params = {
          metadata: { channel_context: { scope: 'DM', channel_type: 'ms_teams' } },
          channel_context: { scope: 'DM', channel_type: 'ms_teams' }
        }.with_indifferent_access

        out = intent_class.new(params: params).send(:feedback_payload)
        expect(out[:kind]).to eq(:dm)
      end
    end
  end

  describe '#system_action_id' do
    it 'returns nil when no system action annotation exists' do
      params = {
        intent_params: { messages: [{ message_content: { content: 'x' } }] },
        metadata: { channel_context: { scope: 'DM', channel_type: 'ms_teams' } }
      }.with_indifferent_access

      expect(intent_class.new(params: params).send(:system_action_id)).to be_nil
    end

    it 'returns system action id from the first matching annotation' do
      params = {
        intent_params: {
          messages: [
            {
              message_content: { content: 'x' },
              action_annotations: [
                { meta: { system_action_info: { id: 'show_my_tickets' } } }
              ]
            }
          ]
        },
        metadata: { channel_context: { scope: 'DM', channel_type: 'ms_teams' } }
      }.with_indifferent_access

      expect(intent_class.new(params: params).send(:system_action_id)).to eq('show_my_tickets')
    end
  end
end
