# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent, type: :unit do
  let(:params) do
    {
      product_ticket_id: 'pt-1',
      intent_params: { messages: [{ message_content: { content: 'created' } }] },
      metadata: { channel_context: { scope: scope } }
    }.with_indifferent_access
  end
  let(:emoji_helper) { instance_double(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper, call: true) }

  before do
    allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new)
      .and_return(emoji_helper)
  end

  context 'when scope is GROUP' do
    let(:scope) { 'GROUP' }

    it 'delegates to CreateServiceRequestIntent::Group' do
      group_handler = instance_double(ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent::Group, call: true)
      expect(ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent::Group).to receive(:new)
        .with(params: params).and_return(group_handler)

      described_class.new(params: params).call
    end

    it 'routes to DM when action annotation points to a private catalog item' do
      private_item = instance_double('CatalogItem', private_item?: true)
      catalog_items = instance_double('CatalogItems')
      allow(catalog_items).to receive(:find_by).with(id: 176_580).and_return(private_item)
      account = instance_double(Account, catalog_items: catalog_items)
      allow(Account).to receive(:current).and_return(account)

      private_params = params.deep_dup
      private_params[:intent_params][:messages][0][:annotations] = [
        {
          type: 'action',
          id: '132355',
          request: { body: '{"catalog_id":176580}' }
        }
      ]

      dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent::Dm, call: true)
      expect(ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent::Dm).to receive(:new)
        .with(params: private_params).and_return(dm_handler)

      described_class.new(params: private_params).call
    end
  end

  describe '#catalog_item_id' do
    let(:scope) { 'GROUP' }
    let(:intent) { described_class.new(params: params) }

    it 'returns catalog_id from action_annotation.request.body JSON (A3 Agent Studio)' do
      params[:intent_params][:messages][0][:annotations] = [
        {
          type: 'action',
          id: '132355',
          request: { body: '{"catalog_id":176580}' }
        }
      ]
      expect(intent.send(:catalog_item_id)).to eq(176580)
    end

    it 'returns nil when request.body omits catalog_id' do
      params[:intent_params][:messages][0][:annotations] = [
        { type: 'action', id: '999' }
      ]
      expect(intent.send(:catalog_item_id)).to be_nil
    end
  end

  context 'when scope is DM' do
    let(:scope) { 'DM' }

    it 'delegates to CreateServiceRequestIntent::Dm' do
      dm_handler = instance_double(ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent::Dm, call: true)
      expect(ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent::Dm).to receive(:new)
        .with(params: params).and_return(dm_handler)

      described_class.new(params: params).call
    end
  end
end
