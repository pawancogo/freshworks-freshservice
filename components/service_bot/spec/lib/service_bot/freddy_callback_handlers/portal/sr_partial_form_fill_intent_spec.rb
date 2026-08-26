# frozen_string_literal: true

require 'rails_helper'
require_relative '../portal/service_items_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::SrPartialFormFillIntent, type: :unit do
  include ServiceBot::FreddyCallbackHandlers::Portal::ServiceItemsParamsHelpers

  def intent_meta
    service_item = create_service_items(visibility: :published, size: 1)
    {"service_item_id": service_item.map(&:id), "fields": fields, "status": "POST_FORM_FILLING_OTHERS"}
  end

  def fields
    [{
      'name': 'employee_first_name',
      'value': 'Shireesha'
    },
      {
        'name': 'employee_last_name',
        'value': 'K'
      },
      {
        'name': 'job_title',
        'value': 'Manager'
      }]
  end

  describe '#call' do
    context 'when intent type is create_service_request_partial_form' do
      it 'returns response to the rts' do
        add_new_user(@account).make_current
        allow_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call).and_return(true)
        ServiceBot::FreddyCallbackHandlers::Portal::SrPartialFormFillIntent.new(params: payload(options: {intent_meta: intent_meta, intent_type: 'create_service_request_partial_form'} )).call
      end
    end

    context 'when item is not present' do
      it 'calls post_cant_find_anything' do
        add_new_user(@account).make_current
        params = payload(options: {intent_meta: { service_item_id: -1 }, intent_type: 'create_service_request_partial_form'})
        intent = ServiceBot::FreddyCallbackHandlers::Portal::SrPartialFormFillIntent.new(params: params)
        allow(intent).to receive(:item).and_return(nil)
        expect(intent).to receive(:post_cant_find_anything)
        intent.call
      end
    end
  end

  describe '#post_cant_find_anything' do
    it 'calls UnknownIntent with the correct params and returns its result' do
      params = payload(options: {intent_meta: { service_item_id: -1 }, intent_type: 'create_service_request_partial_form'})
      intent = described_class.new(params: params)
      unknown_intent_instance = instance_double(ServiceBot::FreddyCallbackHandlers::Portal::UnknownIntent)
      allow(ServiceBot::FreddyCallbackHandlers::Portal::UnknownIntent).to receive(:new).with(params: params).and_return(unknown_intent_instance)
      expect(unknown_intent_instance).to receive(:call).and_return('unknown_intent_result')
      expect(intent.send(:post_cant_find_anything)).to eq('unknown_intent_result')
    end
  end
end
