# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent::Group, type: :unit do
  let(:params) do
    {
      intent_params: {
        messages: [{ message_content: { content: '<p>Channel hello</p>' } }]
      },
      metadata: {
        channel_context: {
          channel_type: 'ms_teams',
          scope: 'GROUP',
          group_id: '99'
        }
      }
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account))
    allow(User).to receive(:current).and_return(instance_double(User, id: 1))
  end

  describe '#call' do
    it 'posts teams_channel_payload with HTML converted for adaptive card' do
      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        teams_channel_payload: { body: { MS_TEAMS: { type: 'ADAPTIVE_CARD' } } }
      )
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new) do |args|
        expect(args[:template_params][:message].to_s).to include('Channel hello')
        factory
      end
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: params).call
    end
  end
end
