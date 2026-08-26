# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItems::Payload, type: :unit do
  let(:dummy_class) do
    Class.new do
      include ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItems::Payload

      attr_accessor :items

      def initialize(params:, items:)
        @params = params
        @items = items
      end

      def public?
        false
      end

      def trace_id
        'trace-abc-123'
      end
    end
  end

  let(:channel_context) { { scope: 'DM', channel_type: 'GCHAT' } }
  let(:params) do
    {
      channel_context: channel_context,
      conversation_id: 'conv-123',
      responses: [{ intent_meta: {} }]
    }.with_indifferent_access
  end

  let(:mock_item) do
    double('CatalogItem', id: 1, title: 'Laptop', direct_url: 'https://example.com/items/1')
  end

  let(:instance) { dummy_class.new(params: params, items: [mock_item, mock_item, mock_item, mock_item]) }

  before do
    allow(Catalog::ItemBlueprint).to receive(:render_as_hash).and_return([
      { id: 1, title: 'Laptop', url: 'https://example.com/items/1' },
      { id: 2, title: 'Monitor', url: 'https://example.com/items/2' },
      { id: 3, title: 'Keyboard', url: 'https://example.com/items/3' }
    ])
    allow(instance).to receive(:template_common_values).and_return({ trace_id: 'trace-abc-123' })
  end

  describe 'SUGGESTION_COUNT' do
    it 'equals 3' do
      expect(described_class::SUGGESTION_COUNT).to eq(3)
    end
  end

  describe '#template_params' do
    it 'returns items and merges template common values' do
      result = instance.send(:template_params, 'DM')
      expect(result).to have_key(:items)
      expect(result[:items]).to be_an(Array)
    end
  end

  describe '#items_to_display' do
    it 'renders items via blueprint and appends tracking params to URLs' do
      result = instance.send(:items_to_display)
      expect(result.size).to eq(3)
      result.each do |item|
        expect(item[:url]).to include('trace_id=trace-abc-123')
        expect(item[:url]).to include('conversation_id=conv-123')
      end
    end
  end

  describe '#gchat_catalog_item_url_with_tracking' do
    it 'appends trace_id and conversation_id with ? separator for clean URLs' do
      result = instance.send(:gchat_catalog_item_url_with_tracking, 'https://example.com/item')
      expect(result).to eq('https://example.com/item?trace_id=trace-abc-123&conversation_id=conv-123')
    end

    it 'appends with & separator when URL already has query params' do
      result = instance.send(:gchat_catalog_item_url_with_tracking, 'https://example.com/item?foo=bar')
      expect(result).to eq('https://example.com/item?foo=bar&trace_id=trace-abc-123&conversation_id=conv-123')
    end

    it 'returns empty string when URL is blank' do
      result = instance.send(:gchat_catalog_item_url_with_tracking, '')
      expect(result).to eq('')
    end
  end

  describe '#suggested_items' do
    it 'returns at most SUGGESTION_COUNT items' do
      result = instance.send(:suggested_items)
      expect(result.size).to eq(3)
    end

    it 'returns all items when fewer than SUGGESTION_COUNT' do
      inst = dummy_class.new(params: params, items: [mock_item])
      result = inst.send(:suggested_items)
      expect(result.size).to eq(1)
    end
  end

  describe '#template_values' do
    it 'delegates to ServiceBot::TemplateValues::ServiceItems' do
      expected = { feedback_controls: { show_more: true } }
      allow(ServiceBot::TemplateValues::ServiceItems).to receive(:new).and_return(double(call: expected))
      result = instance.send(:template_values)
      expect(result).to eq(expected)
      expect(ServiceBot::TemplateValues::ServiceItems).to have_received(:new).with(params: hash_including(:params, :result_items))
    end
  end

  describe '#params (private)' do
    it 'returns hash with params and result_items' do
      result = instance.send(:params)
      expect(result[:result_items]).to eq(instance.items)
    end
  end

  describe '#context_switch?' do
    context 'when scope is GROUP and not public' do
      let(:channel_context) { { scope: 'GROUP', channel_type: 'GCHAT' } }

      it 'returns true' do
        expect(instance.send(:context_switch?)).to be true
      end
    end

    context 'when scope is DM' do
      let(:channel_context) { { scope: 'DM', channel_type: 'GCHAT' } }

      it 'returns false' do
        expect(instance.send(:context_switch?)).to be false
      end
    end
  end

  describe '#context_switch_message' do
    context 'when context_switch? is true' do
      let(:channel_context) { { scope: 'GROUP', channel_type: 'GCHAT' } }

      it 'delegates to ContextSwitchMessageBuilder' do
        builder = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder, call: 'switch_msg')
        allow(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new).and_return(builder)
        expect(instance.send(:context_switch_message)).to eq('switch_msg')
      end
    end

    context 'when context_switch? is false' do
      let(:channel_context) { { scope: 'DM', channel_type: 'GCHAT' } }

      it 'returns nil' do
        expect(instance.send(:context_switch_message)).to be_nil
      end
    end
  end
end
