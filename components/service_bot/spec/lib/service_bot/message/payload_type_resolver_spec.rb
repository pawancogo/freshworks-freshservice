# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Message::PayloadTypeResolver, type: :unit do
  let(:resolver_class) do
    Class.new do
      include ServiceBot::Message::PayloadTypeResolver

      attr_reader :params

      def initialize(params)
        @params = params.with_indifferent_access
      end
    end
  end

  let(:account) { instance_double(Account, id: 42) }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#dm_or_streaming_payload' do
    it 'uses explicit context when passed (merged with stream_id when Redis has a stream entity)' do
      allow(BaseRedis).to receive(:get_key).and_return('stream-99')
      allow(BaseRedis).to receive(:remove_key)

      explicit = { user_email: 'a@b.com', channel_type: 'ms_teams', fs_request_id: 'fs-x' }
      params = {
        metadata: { channel_context: { fs_request_id: 'fs-meta', user_email: 'ignored@b.com', channel_type: 'ms_teams' } }
      }

      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        teams_streaming_payload: { ok: 1 }
      )
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        hash_including(
          context: hash_including(:user_email, :stream_id, :fs_request_id),
          template: :simple_message_msteams,
          template_params: { message: 'hi' }
        )
      ).and_return(factory)

      resolver_class.new(params).dm_or_streaming_payload(
        template: :simple_message_msteams,
        template_params: { message: 'hi' },
        context: explicit
      )
    end

    it 'falls back to metadata.channel_context then root channel_context when context is omitted' do
      allow(BaseRedis).to receive(:get_key).and_return(nil)

      params = {
        metadata: { channel_context: { user_email: 'u@x.com', channel_type: 'ms_teams', fs_request_id: 'fs-1' } }
      }
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { dm: 1 })
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        hash_including(context: hash_including(:user_email, :fs_request_id))
      ).and_return(factory)

      resolver_class.new(params).dm_or_streaming_payload(
        template: :simple_message_msteams,
        template_params: { message: 'x' }
      )
    end
  end

  describe '#valid_stream_id (via dm_or_streaming branch)' do
    it 'logs and uses teams_dm_payload when stream id is INVALID_STREAM_ID' do
      allow(BaseRedis).to receive(:get_key).and_return(ServiceBot::INVALID_STREAM_ID)
      allow(BaseRedis).to receive(:remove_key)
      allow(Rails.logger).to receive(:info)

      params = { metadata: { channel_context: { fs_request_id: 'fs-bad', channel_type: 'ms_teams', user_email: 'u@e.com' } } }
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { plain: 1 })
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)

      resolver_class.new(params).dm_or_streaming_payload(
        template: :simple_message_msteams,
        template_params: { message: 'm' }
      )

      expect(Rails.logger).to have_received(:info).with(/No valid stream ID/)
    end
  end
end
