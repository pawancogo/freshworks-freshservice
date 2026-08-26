# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItemsIntent, type: :unit do
  let(:params) do
    {
      conversation_id: 'conv_001',
      message_id: 'msg_001',
      channel_context: { scope: 'GROUP' },
      responses: [
        {
          intent_meta: {
            service_items: [{ id: 1, name: 'Reset Password' }]
          }
        }
      ]
    }.with_indifferent_access
  end

  subject(:intent_handler) { described_class.new(params: params) }

  let(:items_double) { double('ServiceItems', process: processed_items, private_items_present?: false) }
  let(:processed_items) { double('processed_items', present?: true, private_items_present?: false) }

  before do
    allow(ServiceBot::Intents::ServiceItems)
      .to receive(:new)
      .and_return(items_double)
  end

  describe '#call' do
    context 'when va_summarize_enabled? and dm_scope?' do
      before do
        allow(Account).to receive(:current).and_return(double('Account', va_summarize_enabled?: true))
        allow(intent_handler).to receive(:dm_scope?).and_return(true)
      end

      it 'calls post_cant_find_anything (UnknownIntent)' do
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::UnknownIntent).to receive(:call).once
        intent_handler.call
      end
    end

    context 'when items are present' do
      before do
        allow(Account).to receive(:current).and_return(double('Account', va_summarize_enabled?: false))
      end

      it 'calls PrivateHandler when type is private' do
        allow(intent_handler).to receive(:type).and_return(:private)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItems::PrivateHandler).to receive(:call).once
        intent_handler.call
      end

      it 'calls PublicHandler when type is public' do
        allow(intent_handler).to receive(:type).and_return(:public)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItems::PublicHandler).to receive(:call).once
        intent_handler.call
      end
    end

    context 'when no items' do
      before do
        allow(Account).to receive(:current).and_return(double('Account', va_summarize_enabled?: false))
        allow(ServiceBot::Intents::ServiceItems).to receive(:new).and_return(double('ServiceItems', process: []))
      end

      it 'calls post_cant_find_anything' do
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::UnknownIntent).to receive(:call).once
        intent_handler.call
      end
    end
  end

  describe '#type' do
    context 'when group_scope? is true' do
      before do
        allow(intent_handler).to receive(:group_scope?).and_return(true)
      end

      it 'returns :public' do
        expect(intent_handler.send(:type)).to eq(:public)
      end
    end

    context 'when dm_scope? is true' do
      before do
        allow(intent_handler).to receive(:dm_scope?).and_return(true)
        allow(intent_handler).to receive(:group_scope?).and_return(false)
      end

      it 'returns :private' do
        expect(intent_handler.send(:type)).to eq(:private)
      end
    end

    context 'when items have private_items_present?' do
      let(:processed_items_with_private) { double('processed_items', present?: true, private_items_present?: true) }

      before do
        allow(intent_handler).to receive(:group_scope?).and_return(false)
        allow(intent_handler).to receive(:dm_scope?).and_return(false)
        allow(ServiceBot::Intents::ServiceItems).to receive(:new).and_return(double('ServiceItems', process: processed_items_with_private))
      end

      it 'returns :private' do
        expect(intent_handler.send(:type)).to eq(:private)
      end
    end

    context 'when not group or dm scope and no private items' do
      before do
        allow(intent_handler).to receive(:group_scope?).and_return(false)
        allow(intent_handler).to receive(:dm_scope?).and_return(false)
      end

      it 'returns :public' do
        expect(intent_handler.send(:type)).to eq(:public)
      end
    end
  end

  describe '#items' do
    it 'delegates to ServiceBot::Intents::ServiceItems with freddy_response, limit, conversation_id and message_id' do
      expected_args = params[:responses][0].merge(
        limit: 1,
        conversation_id: params[:conversation_id],
        message_id: params[:message_id]
      )
      expect(ServiceBot::Intents::ServiceItems).to receive(:new).with(expected_args).and_return(items_double)
      intent_handler.send(:items)
    end

    it 'memoizes the result' do
      intent_handler.send(:items)
      intent_handler.send(:items)
      expect(ServiceBot::Intents::ServiceItems).to have_received(:new).once
    end
  end

  describe '#size' do
    it 'returns size from freddy_response intent_meta service_items' do
      expect(intent_handler.send(:size)).to eq(1)
    end
  end

  describe '#freddy_response' do
    it 'returns first response from params' do
      expect(intent_handler.send(:freddy_response)).to eq(params[:responses][0])
    end
  end
end
