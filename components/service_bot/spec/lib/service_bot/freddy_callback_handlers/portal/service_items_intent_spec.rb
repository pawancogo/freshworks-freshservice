# frozen_string_literal: true

require 'rails_helper'
require_relative '../portal/service_items_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::ServiceItemsIntent, type: :unit do
  include ServiceBot::FreddyCallbackHandlers::Portal::ServiceItemsParamsHelpers

  describe '#call' do
    let(:params) { payload(options: {intent_meta: {'service_items': items_intent_meta(input_items)}, intent_type: 'service_items'}) }
    let(:input_items) { create_service_items(visibility: :published, size: 3) }
    subject { described_class.new(params: params) }

    context 'when items are present' do
      it 'calls post_message_to_handler' do
        add_new_user(@account).make_current
        allow_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call).and_return(true)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Portal::ServiceItemsIntent).to receive(:post_message_to_handler)
        subject.call
      end
    end

    context 'when items are not present' do
      it 'calls post_cant_find_anything' do
        add_new_user(@account).make_current
        allow(subject).to receive(:items).and_return([])
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Portal::ServiceItemsIntent).to receive(:post_cant_find_anything)
        subject.call
      end

      it 'returns true when post_cant_find_anything is called' do
        add_new_user(@account).make_current
        allow(subject).to receive(:items).and_return([])
        allow(subject).to receive(:post_cant_find_anything).and_return(true)
        expect(subject.call).to eq(true)
      end
    end
  end

  describe '#template_name' do
    it 'returns :simple_message' do
      expect(described_class.new(params: {}).send(:template_name)).to eq(:simple_message)
    end
  end

  describe '#template_params' do
    it 'returns message with message_text' do
      allow_any_instance_of(described_class).to receive(:message_text).and_return('Test message')
      expect(described_class.new(params: {}).send(:template_params)).to eq({ message: 'Test message' })
    end
  end

  describe '#post_cant_find_anything' do
    it 'calls UnknownIntent with the correct params and returns its result' do
      params = payload(options: {intent_meta: { service_items: [] }, intent_type: 'service_items'})
      intent = described_class.new(params: params)
      unknown_intent_instance = instance_double(ServiceBot::FreddyCallbackHandlers::Portal::UnknownIntent)
      allow(ServiceBot::FreddyCallbackHandlers::Portal::UnknownIntent).to receive(:new).with(params: params).and_return(unknown_intent_instance)
      expect(unknown_intent_instance).to receive(:call).and_return('unknown_intent_result')
      expect(intent.send(:post_cant_find_anything)).to eq('unknown_intent_result')
    end
  end

end
