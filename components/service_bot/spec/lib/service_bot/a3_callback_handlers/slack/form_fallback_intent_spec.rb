# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent, type: :unit do
  def base_params(overrides = {})
    {
      product_ticket_id: 'p1',
      intent_params: {
        messages: [
          {
            message_content: { content: 'x' },
            service_item_data: {
              catalog_id: 10,
              form_completion_type: 'COMPLEX',
              field_values: []
            }
          }
        ]
      },
      metadata: {
        channel_context: {
          scope: 'GROUP',
          conversation_id: 'c1',
          channel_type: 'SLACK'
        }
      }
    }.deep_merge(overrides).with_indifferent_access
  end

  let(:catalog_item) do
    double(
      'CatalogItem',
      id: 10,
      name: 'Cat',
      display_id: 'SR-1',
      private_item?: false,
      catalog_item_url: 'https://example.test/cat'
    )
  end

  let(:account) do
    instance_double(
      Account,
      mee_channel_form_filling_disabled?: false,
      multiturn_support_in_slack_channel?: true,
      chat_ai_agent_studio_enabled?: true,
      catalog_items: double(find_by: catalog_item)
    )
  end

  before { allow(Account).to receive(:current).and_return(account) }

  describe '#call' do
    it 'delegates to UnknownIntent when catalog item is missing' do
      allow(account).to receive(:catalog_items).and_return(double(find_by: nil))
      unknown = instance_double(ServiceBot::A3CallbackHandlers::Slack::UnknownIntent, call: :from_unknown)

      expect(ServiceBot::A3CallbackHandlers::Slack::UnknownIntent).to receive(:new)
        .with(params: base_params).and_return(unknown)

      expect(described_class.new(params: base_params).call).to eq(:from_unknown)
    end

    it 'routes to DM handler when scope is DM' do
      params = base_params(metadata: { channel_context: { scope: 'DM', conversation_id: 'c1' } })
      dm = instance_double(ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::Dm, call: :dm_done)

      expect(ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::Dm).to receive(:new)
        .with(params: params).and_return(dm)

      expect(described_class.new(params: params).call).to eq(:dm_done)
    end

    it 'routes to Group handler when item exists and private? is false (multiturn + agent studio + complex)' do
      params = base_params
      group = instance_double(ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::Group, call: :g_done)

      expect(ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::Group).to receive(:new)
        .with(params: params).and_return(group)

      expect(described_class.new(params: params).call).to eq(:g_done)
    end

    it 'treats as group channel when mee_channel_form_filling_disabled and group_scope (private? returns false)' do
      allow(account).to receive(:mee_channel_form_filling_disabled?).and_return(true)
      params = base_params
      group = instance_double(ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::Group, call: :ok)

      expect(ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::Group).to receive(:new).and_return(group)

      described_class.new(params: params).call
    end
  end

  describe '#post_item_not_found' do
    it 'calls UnknownIntent' do
      allow(account).to receive(:catalog_items).and_return(double(find_by: nil))
      intent = described_class.new(params: base_params)
      unknown = instance_double(ServiceBot::A3CallbackHandlers::Slack::UnknownIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Slack::UnknownIntent).to receive(:new)
        .with(params: base_params).and_return(unknown)

      intent.send(:post_item_not_found)
    end
  end
end
