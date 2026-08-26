# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent, type: :unit do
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
          channel_type: 'MS_TEAMS'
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
      conversational_support_in_msteams_channel?: true,
      chat_ai_agent_studio_enabled?: true,
      msteams_v2_account?: true,
      catalog_items: catalog_items_relation
    )
  end

  let(:catalog_items_relation) do
    rel = double('CatalogItemsRelation')
    allow(rel).to receive(:find_by).with(id: 10).and_return(catalog_item)
    rel
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(instance_double(User, id: 1))
  end

  describe '#service_item_data' do
    it 'returns an empty hash when the first message has no service_item_data' do
      p = base_params.deep_dup
      p[:intent_params][:messages][0].delete(:service_item_data)

      expect(described_class.new(params: p).send(:service_item_data)).to eq({}.with_indifferent_access)
    end
  end

  describe '#item' do
    it 'returns nil when catalog_id is blank so #call routes to UnknownIntent' do
      p = base_params.deep_dup
      p[:intent_params][:messages][0][:service_item_data][:catalog_id] = nil

      unknown = instance_double(ServiceBot::A3CallbackHandlers::Msteams::UnknownIntent, call: :from_unknown)
      expect(ServiceBot::A3CallbackHandlers::Msteams::UnknownIntent).to receive(:new)
        .with(params: p).and_return(unknown)

      expect(described_class.new(params: p).call).to eq(:from_unknown)
    end
  end

  describe '#call' do
    it 'delegates to UnknownIntent when catalog item is missing' do
      rel = double('CatalogItemsRelation')
      allow(rel).to receive(:find_by).with(id: 10).and_return(nil)
      allow(account).to receive(:catalog_items).and_return(rel)
      unknown = instance_double(ServiceBot::A3CallbackHandlers::Msteams::UnknownIntent, call: :from_unknown)
      expect(ServiceBot::A3CallbackHandlers::Msteams::UnknownIntent).to receive(:new)
        .with(params: base_params).and_return(unknown)

      expect(described_class.new(params: base_params).call).to eq(:from_unknown)
    end

    it 'routes to V2DmHandler when scope is DM and account is MS Teams V2' do
      params = base_params(metadata: { channel_context: { scope: 'DM', conversation_id: 'c1', channel_type: 'MS_TEAMS' } })
      dm = instance_double(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::V2DmHandler, call: :dm_done)

      expect(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::V2DmHandler).to receive(:new)
        .with(params: params).and_return(dm)

      expect(described_class.new(params: params).call).to eq(:dm_done)
    end

    it 'routes to V1DmHandler when scope is DM and account is not MS Teams V2' do
      allow(account).to receive(:msteams_v2_account?).and_return(false)
      params = base_params(metadata: { channel_context: { scope: 'DM', conversation_id: 'c1', channel_type: 'MS_TEAMS' } })
      dm = instance_double(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::V1DmHandler, call: :dm_done)

      expect(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::V1DmHandler).to receive(:new)
        .with(params: params).and_return(dm)

      expect(described_class.new(params: params).call).to eq(:dm_done)
    end

    it 'routes to Group handler when item exists and private? is false (msteams multiturn + agent studio + complex public item)' do
      params = base_params
      group = instance_double(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::Group, call: :g_done)

      expect(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::Group).to receive(:new)
        .with(params: params).and_return(group)

      expect(described_class.new(params: params).call).to eq(:g_done)
    end

    it 'treats as group channel when mee_channel_form_filling_disabled and group_scope (private? returns false)' do
      allow(account).to receive(:mee_channel_form_filling_disabled?).and_return(true)
      params = base_params
      group = instance_double(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::Group, call: :ok)

      expect(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::Group).to receive(:new).and_return(group)

      described_class.new(params: params).call
    end
  end

  describe '#catalog_id' do
    it 'returns service_item_data catalog_id' do
      expect(described_class.new(params: base_params).send(:catalog_id)).to eq(10)
    end
  end

  describe '#complex_form?' do
    it 'is true when form_completion_type is COMPLEX' do
      expect(described_class.new(params: base_params).send(:complex_form?)).to be true
    end
  end

  describe '#type' do
    it 'returns :v2_dm when private? is true and account is MS Teams V2' do
      intent = described_class.new(params: base_params)
      allow(intent).to receive(:private?).and_return(true)
      expect(intent.send(:type)).to eq(:v2_dm)
    end

    it 'returns :v1_dm when private? is true and account is MS Teams V1' do
      allow(account).to receive(:msteams_v2_account?).and_return(false)
      intent = described_class.new(params: base_params)
      allow(intent).to receive(:private?).and_return(true)
      expect(intent.send(:type)).to eq(:v1_dm)
    end

    it 'returns :GROUP when private? is false' do
      intent = described_class.new(params: base_params)
      allow(intent).to receive(:private?).and_return(false)
      expect(intent.send(:type)).to eq(:GROUP)
    end
  end

  describe '#post_item_not_found' do
    it 'calls UnknownIntent with the same params' do
      rel = double('CatalogItemsRelation')
      allow(rel).to receive(:find_by).with(id: 10).and_return(nil)
      allow(account).to receive(:catalog_items).and_return(rel)
      intent = described_class.new(params: base_params)
      unknown = instance_double(ServiceBot::A3CallbackHandlers::Msteams::UnknownIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::UnknownIntent).to receive(:new)
        .with(params: base_params).and_return(unknown)

      intent.send(:post_item_not_found)
    end
  end
end
