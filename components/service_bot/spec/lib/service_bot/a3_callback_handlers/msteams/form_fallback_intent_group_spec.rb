# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::Group, type: :unit do
  let(:params) do
    {
      product_ticket_id: 'pt',
      intent_params: {
        messages: [
          {
            message_content: { content: 'hi' },
            service_item_data: { catalog_id: 1, form_completion_type: 'COMPLEX', field_values: [] }
          }
        ]
      },
      metadata: {
        channel_context: {
          channel_type: 'ms_teams',
          scope: 'GROUP',
          group_id: 'g1',
          conversation_id: 'conv-g'
        }
      }
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account))
    allow(User).to receive(:current).and_return(instance_double(User, id: 1))
    allow(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::TemplateParams).to receive(:new)
      .and_return(instance_double(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::TemplateParams, call: { item_name: 'Cat' }))
  end

  describe '#payload' do
    it 'builds teams_sr_partial_form_fill with TemplateParams merged into the factory' do
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_channel_payload: { built: true })
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        hash_including(
          context: hash_including(:group_id, :conversation_id),
          template: :teams_sr_partial_form_fill,
          template_params: hash_including(:item_name)
        )
      ).and_return(factory)

      described_class.new(params: params).send(:payload)
    end
  end

  describe '#call' do
    it 'posts teams_channel_payload for partial form fill in channel' do
      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        teams_channel_payload: { ch: 1 }
      )
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      post = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { ch: 1 }).and_return(post)

      described_class.new(params: params).call
    end
  end
end
