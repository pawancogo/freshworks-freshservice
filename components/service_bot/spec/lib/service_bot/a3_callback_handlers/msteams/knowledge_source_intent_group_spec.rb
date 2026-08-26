# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::Group, type: :unit do
  let(:params) do
    {
      intent_params: {
        messages: [{ message_content: { content: '<p>K</p>' }, annotations: [] }]
      },
      metadata: {
        channel_context: {
          channel_type: 'ms_teams',
          scope: 'GROUP',
          group_id: '88'
        }
      }
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account))
    allow(User).to receive(:current).and_return(instance_double(User, id: 1))
    allow(ServiceBot::Services::A3::KnowledgeSourcePayload).to receive(:new).and_return(
      instance_double(ServiceBot::Services::A3::KnowledgeSourcePayload, payload: { message: 'm', sources: [] })
    )
  end

  describe '#call' do
    it 'posts teams_channel_payload for the group knowledge card' do
      inner_payload = { body: { MS_TEAMS: { type: 'ADAPTIVE_CARD' } } }
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory)
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      allow(factory).to receive(:teams_channel_payload).and_return(inner_payload)

      post = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: inner_payload).and_return(post)

      described_class.new(params: params).call
    end
  end

  describe 'private helpers' do
    it 'builds markdown citation text when url is present and returns title when blank' do
      handler = described_class.new(params: params)
      expect(handler.send(:build_url, { title: 'Guide', url: 'https://kb.example.com/g' })).to eq('📖 [Guide](https://kb.example.com/g)')
      expect(handler.send(:build_url, { title: 'Only title', url: '' })).to eq('Only title')
    end
  end
end
