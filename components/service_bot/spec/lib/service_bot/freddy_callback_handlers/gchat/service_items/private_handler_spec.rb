# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../freddy_callback_handlers/service_items_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItems::PrivateHandler, type: :controller do
  include ServiceItemsParamsHelpers
  include Catalog::ItemHelper

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
    allow(SlackBlockKitBuilder).to receive(:render).and_return({ 'cards' => [] })
  end

  def gchat_intent_payload(scope:, solution_articles_enabled: true, input_items: nil)
    items = input_items || create_service_items(size: 2)
    payload = intent_payload(service_items: items_intent_meta(items), solution_articles_enabled: solution_articles_enabled, scope: scope)
    # intent_payload uses symbol keys for :channel_context; do not use string-key access here.
    payload.deep_merge(channel_context: payload[:channel_context].merge(channel_type: 'gchat'))
  end

  describe '#ask_user_to_check_dm_payload' do
    it 'builds channel payload with gchat_simple_message template and channel_context' do
      items = create_service_items(size: 1)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

      handler = described_class.new(items: items, params: params)
      handler.send(:ask_user_to_check_dm_payload)

      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        context: hash_including(channel_type: 'gchat'),
        template: :gchat_simple_message,
        template_params: hash_including(:message)
      )
    end

    it 'returns payload with realm gchat' do
      items = create_service_items(size: 1)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)

      handler = described_class.new(items: items, params: params)
      payload = handler.send(:ask_user_to_check_dm_payload)

      expect(payload[:realm]).to eq('gchat')
      expect(payload[:body]).to have_key('GCHAT')
    end
  end

  describe '#check_dm_message' do
    it 'returns gchat service_item_private_message when conversational_support (va_summarize) is enabled' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      items = create_service_items(size: 1)
      handler = described_class.new(items: items, params: gchat_intent_payload(scope: 'GROUP'))

      # Gchat PrivateHandler always uses the integration copy (no va_summarize branch in source).
      expect(handler.send(:check_dm_message)).to eq(I18n.t('integrations.service_bot.gchat.service_item_private_message'))
    end

    it 'returns gchat service_item_private_message when conversational_support is disabled' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      items = create_service_items(size: 1)
      handler = described_class.new(items: items, params: gchat_intent_payload(scope: 'GROUP'))

      expect(handler.send(:check_dm_message)).to eq(I18n.t('integrations.service_bot.gchat.service_item_private_message'))
    end
  end

  describe '#post_item_suggestions_payload' do
    it 'builds dm_payload with gchat_service_item_suggestions_in_dm template' do
      items = create_service_items(size: 2)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

      handler = described_class.new(items: items, params: params)
      handler.send(:post_item_suggestions_payload)

      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        context: params[:channel_context],
        template: :gchat_service_item_suggestions_in_dm,
        template_params: hash_including(:items, :gchat_feedback_thumbs_up_payload, :gchat_feedback_thumbs_down_payload)
      )
    end

  end

  describe 'initialization' do
    it 'sets items and params' do
      items = create_service_items(size: 1)
      params = gchat_intent_payload(scope: 'DM', input_items: items)
      handler = described_class.new(items: items, params: params)

      expect(handler.instance_variable_get(:@items)).to eq(items)
      expect(handler.instance_variable_get(:@params)).to eq(params)
    end
  end

  describe '#call (active tests for line coverage)' do
    before do
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      allow_any_instance_of(described_class).to receive(:dm_scope?).and_return(true)
    end

    it 'executes ask_user_to_check_dm_in_channel and post_item_suggestions_to_dm' do
      items = create_service_items(size: 1)
      params = gchat_intent_payload(scope: 'DM', input_items: items)
      handler = described_class.new(items: items, params: params)
      expect(handler).to receive(:ask_user_to_check_dm_in_channel).and_call_original
      expect(handler).to receive(:post_item_suggestions_to_dm).and_call_original
      handler.call
    end

    it 'skips check_dm_in_channel when scope is DM' do
      items = create_service_items(size: 1)
      params = gchat_intent_payload(scope: 'DM', input_items: items)
      handler = described_class.new(items: items, params: params)
      expect(handler).not_to receive(:post_check_dm_message_in_channel)
      handler.call
    end

    it 'posts check_dm message in channel when scope is GROUP' do
      allow_any_instance_of(described_class).to receive(:dm_scope?).and_return(false)
      items = create_service_items(size: 1)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).at_least(:twice).and_return(double(call: 'ok'))
      described_class.new(items: items, params: params).call
    end
  end

  describe '#public? (private)' do
    it 'returns false for PrivateHandler' do
      items = create_service_items(size: 1)
      params = gchat_intent_payload(scope: 'DM', input_items: items)
      handler = described_class.new(items: items, params: params)
      expect(handler.send(:public?)).to be false
    end
  end

  describe 'ServiceItems::Payload module methods' do
    describe '#gchat_catalog_item_url_with_tracking (private)' do
      let(:items) { create_service_items(size: 1) }
      let(:params) { gchat_intent_payload(scope: 'DM', input_items: items) }
      let(:handler) { described_class.new(items: items, params: params) }

      it 'returns blank url as-is' do
        expect(handler.send(:gchat_catalog_item_url_with_tracking, '')).to eq('')
      end

      it 'appends trace_id and conversation_id to URL without query string' do
        result = handler.send(:gchat_catalog_item_url_with_tracking, 'https://example.com/item')
        expect(result).to include('trace_id=')
        expect(result).to include('conversation_id=')
        expect(result).to start_with('https://example.com/item?')
      end

      it 'uses & separator when URL already has query string' do
        result = handler.send(:gchat_catalog_item_url_with_tracking, 'https://example.com/item?existing=true')
        expect(result).to include('&trace_id=')
      end
    end

    describe '#context_switch? (private)' do
      let(:items) { create_service_items(size: 1) }

      it 'returns true for GROUP scope with private item' do
        handler = described_class.new(items: items, params: gchat_intent_payload(scope: 'GROUP'))
        allow(handler).to receive(:public?).and_return(false)
        expect(handler.send(:context_switch?)).to be true
      end

      it 'returns false for DM scope' do
        handler = described_class.new(items: items, params: gchat_intent_payload(scope: 'DM'))
        expect(handler.send(:context_switch?)).to be false
      end

      it 'returns false for GROUP scope with public item' do
        handler = described_class.new(items: items, params: gchat_intent_payload(scope: 'GROUP'))
        allow(handler).to receive(:public?).and_return(true)
        expect(handler.send(:context_switch?)).to be false
      end
    end

    describe '#context_switch_message (private)' do
      let(:items) { create_service_items(size: 1) }

      it 'returns nil when not a context switch scenario' do
        handler = described_class.new(items: items, params: gchat_intent_payload(scope: 'DM'))
        expect(handler.send(:context_switch_message)).to be_nil
      end

      it 'delegates to ContextSwitchMessageBuilder when context_switch? is true' do
        handler = described_class.new(items: items, params: gchat_intent_payload(scope: 'GROUP'))
        allow(handler).to receive(:public?).and_return(false)
        allow(ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder).to receive(:new).and_return(
          double('Builder', call: 'Continue in this channel')
        )
        expect(handler.send(:context_switch_message)).to eq('Continue in this channel')
      end
    end

    describe '#suggested_items (private)' do
      it 'returns up to SUGGESTION_COUNT (3) items' do
        items = create_service_items(size: 5)
        handler = described_class.new(items: items, params: gchat_intent_payload(scope: 'DM', input_items: items))
        expect(handler.send(:suggested_items).size).to eq(3)
      end

      it 'returns all items when count is less than SUGGESTION_COUNT' do
        items = create_service_items(size: 2)
        handler = described_class.new(items: items, params: gchat_intent_payload(scope: 'DM', input_items: items))
        expect(handler.send(:suggested_items).size).to eq(2)
      end
    end

    describe '#items_to_display (private)' do
      it 'maps blueprint items and appends tracking URL to each' do
        items = create_service_items(size: 1)
        params = gchat_intent_payload(scope: 'DM', input_items: items)
        handler = described_class.new(items: items, params: params)
        allow(Catalog::ItemBlueprint).to receive(:render_as_hash).and_return(
          [{ url: 'https://example.com/item/1', name: 'Laptop' }]
        )
        result = handler.send(:items_to_display)
        expect(result.first[:url]).to include('trace_id=')
        expect(result.first[:url]).to include('conversation_id=')
      end

      it 'passes gchat_suggested_items_view to blueprint' do
        items = create_service_items(size: 1)
        params = gchat_intent_payload(scope: 'DM', input_items: items)
        handler = described_class.new(items: items, params: params)
        allow(Catalog::ItemBlueprint).to receive(:render_as_hash).and_return([])
        handler.send(:items_to_display)
        expect(Catalog::ItemBlueprint).to have_received(:render_as_hash).with(anything, view: :gchat_suggested_items_view)
      end
    end

    describe '#template_params (private)' do
      it 'returns hash with items key containing items_to_display' do
        items = create_service_items(size: 1)
        params = gchat_intent_payload(scope: 'DM', input_items: items)
        handler = described_class.new(items: items, params: params)
        allow(Catalog::ItemBlueprint).to receive(:render_as_hash).and_return([{ url: nil, name: 'Item' }])
        result = handler.send(:template_params, 'DM')
        expect(result).to have_key(:items)
      end
    end
  end
end
