# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Gchat::ChannelContext, type: :unit do
  let(:host) do
    Class.new do
      include ServiceBot::ExperienceHandler::Gchat::ChannelContext

      def initialize(params)
        @params = params
      end
    end
  end

  let(:profile_unique_id) { 'user@example.com' }
  let(:channel_unique_id) { 'spaces/AAAAxYz' }
  let(:json_value) do
    { 'parent_thread_id' => 'spaces/AAAAxYz/threads/TTT', 'group_id' => 'GRP-1' }.to_json
  end

  let(:params) do
    {
      'app_users' => [{ 'profile' => { 'profile_unique_id' => profile_unique_id } }],
      'client' => { 'channel_unique_id' => channel_unique_id },
      'action_block' => {
        'payload' => {
          'action' => { 'parameters' => [{ 'key' => 'value', 'value' => json_value }] }
        }
      }
    }.with_indifferent_access
  end

  subject(:instance) { host.new(params) }

  describe '#channel_context' do
    it 'builds the gchat channel context from preserved_context and params' do
      expect(instance.channel_context).to eq(
        channel_type: 'gchat',
        channel_thread_id: 'spaces/AAAAxYz/threads/TTT',
        realm_workspace_id: channel_unique_id,
        group_id: 'GRP-1',
        user_email: profile_unique_id
      )
    end
  end

  describe '#user_email' do
    it 'returns the profile_unique_id for the first app user' do
      expect(instance.user_email).to eq(profile_unique_id)
    end
  end

  describe '#preserved_context' do
    it 'memoizes the parsed CardClickPayload' do
      expect(ServiceBot::ExperienceHandler::Gchat::CardClickPayload)
        .to receive(:parse).once.and_call_original

      2.times { instance.preserved_context }
    end

    it 'returns an empty hash when no click payload is present' do
      bare_params = {
        'app_users' => [{ 'profile' => { 'profile_unique_id' => profile_unique_id } }],
        'client' => { 'channel_unique_id' => channel_unique_id }
      }.with_indifferent_access

      bare = host.new(bare_params)
      expect(bare.preserved_context).to eq({})
      expect(bare.channel_context[:channel_thread_id]).to be_nil
      expect(bare.channel_context[:group_id]).to be_nil
    end
  end
end
