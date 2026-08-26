# frozen_string_literal: true

require 'rails_helper'
require_relative 'form_fallback_params_helper'
require_relative '../../freddy_callback_handlers/portal/service_items_params_helpers'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::FormFallbackIntent, type: :unit do
  include ServiceBot::A3CallbackHandlers::Portal::FormFallbackParamsHelper
  include ServiceBot::FreddyCallbackHandlers::Portal::ServiceItemsParamsHelpers

  describe '#call' do
    before { add_new_user(@account).make_current }

    context 'when service_item_data form_completion_type is PARTIAL' do
      it 'delegates to FormFallbackPartialIntent' do
        items = create_service_items(visibility: :published, size: 1)
        params = partial_form_fallback_params(catalog_id: items.first.id)

        partial_handler = instance_double(ServiceBot::A3CallbackHandlers::Portal::FormFallbackPartialIntent, call: true)
        expect(ServiceBot::A3CallbackHandlers::Portal::FormFallbackPartialIntent).to receive(:new).with(params: params).and_return(partial_handler)
        expect(partial_handler).to receive(:call)

        described_class.new(params: params).call
      end
    end

    context 'when service_item_data form_completion_type is COMPLEX' do
      it 'delegates to FormFallbackComplexIntent' do
        items = create_service_items(visibility: :published, size: 1)
        params = complex_form_fallback_params(catalog_id: items.first.id)

        complex_handler = instance_double(ServiceBot::A3CallbackHandlers::Portal::FormFallbackComplexIntent, call: true)
        expect(ServiceBot::A3CallbackHandlers::Portal::FormFallbackComplexIntent).to receive(:new).with(params: params).and_return(complex_handler)
        expect(complex_handler).to receive(:call)

        described_class.new(params: params).call
      end
    end
  end
end
