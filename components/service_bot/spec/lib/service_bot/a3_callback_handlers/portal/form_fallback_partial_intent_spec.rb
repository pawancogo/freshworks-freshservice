# frozen_string_literal: true

require 'rails_helper'
require_relative 'form_fallback_params_helper'
require_relative '../../freddy_callback_handlers/portal/service_items_params_helpers'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::FormFallbackPartialIntent, type: :unit do
  include ServiceBot::A3CallbackHandlers::Portal::FormFallbackParamsHelper
  include ServiceBot::FreddyCallbackHandlers::Portal::ServiceItemsParamsHelpers

  before { add_new_user(@account).make_current }

  describe '#call' do
    context 'when catalog item is present' do
      it 'calls post_message_to_handler and pushes to RTS' do
        items = create_service_items(visibility: :published, size: 1)
        catalog_id = items.first.id
        field_values = [{ 'name' => 'field1', 'value' => 'v1' }]
        params = partial_form_fallback_params(catalog_id: catalog_id, field_values: field_values)

        push_to_rts = instance_double(ServiceBot::Rts::PushToRts, call: true)
        allow(ServiceBot::Rts::PushToRts).to receive(:new).and_return(push_to_rts)

        described_class.new(params: params).call

        expect(ServiceBot::Rts::PushToRts).to have_received(:new).with(params: hash_including(:channel_name, :ti, :message))
        expect(push_to_rts).to have_received(:call)
      end

      it 'does not call UnknownIntent' do
        items = create_service_items(visibility: :published, size: 1)
        params = partial_form_fallback_params(catalog_id: items.first.id)
        allow(ServiceBot::Rts::PushToRts).to receive(:new).and_return(double(call: true))

        expect(ServiceBot::A3CallbackHandlers::Portal::UnknownIntent).not_to receive(:new)

        described_class.new(params: params).call
      end
    end

    context 'when catalog item is not present' do
      it 'calls post_cant_find_anything via UnknownIntent' do
        params = partial_form_fallback_params(catalog_id: 999_999)
        unknown_handler = instance_double(ServiceBot::A3CallbackHandlers::Portal::UnknownIntent, call: true)
        allow(ServiceBot::A3CallbackHandlers::Portal::UnknownIntent).to receive(:new).with(params: params).and_return(unknown_handler)

        described_class.new(params: params).call

        expect(unknown_handler).to have_received(:call)
      end

      it 'does not push to RTS' do
        params = partial_form_fallback_params(catalog_id: 999_999)
        allow(ServiceBot::A3CallbackHandlers::Portal::UnknownIntent).to receive(:new).and_return(double(call: true))

        expect(ServiceBot::Rts::PushToRts).not_to receive(:new)

        described_class.new(params: params).call
      end
    end
  end

  describe '#template_name' do
    it 'returns :sr_partial_form_fill' do
      params = partial_form_fallback_params(catalog_id: 1)
      expect(described_class.new(params: params).send(:template_name)).to eq(:sr_partial_form_fill)
    end
  end

  describe '#template_params' do
    it 'includes message, service_item_id (item.id) and fields from field_values' do
      field_values = [{ 'name' => 'f1', 'value' => 'v1' }]
      params = partial_form_fallback_params(catalog_id: 10, field_values: field_values, message_content: 'Fill the form')
      intent = described_class.new(params: params)
      item_double = double('Item', id: 10)
      allow(intent).to receive(:item).and_return(item_double)

      expect(intent.send(:template_params)).to include(
        message: 'Fill the form',
        service_item_id: 10,
        fields: field_values
      )
    end
  end
end
