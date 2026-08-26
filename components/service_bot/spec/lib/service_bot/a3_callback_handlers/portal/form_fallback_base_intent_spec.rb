# frozen_string_literal: true

require 'rails_helper'
require_relative 'form_fallback_params_helper'
require_relative '../../freddy_callback_handlers/portal/service_items_params_helpers'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::FormFallbackBaseIntent, type: :unit do
  include ServiceBot::A3CallbackHandlers::Portal::FormFallbackParamsHelper
  include ServiceBot::FreddyCallbackHandlers::Portal::ServiceItemsParamsHelpers

  describe 'service_item_data extraction' do
    before { add_new_user(@account).make_current }

    it 'extracts catalog_id from service_item_data' do
      params = form_fallback_params(form_completion_type: 'PARTIAL', catalog_id: 42)
      intent = described_class.new(params: params)
      expect(intent.send(:catalog_id)).to eq(42)
    end

    it 'extracts catalog_id when catalog_id is string (display_id)' do
      params = form_fallback_params(form_completion_type: 'PARTIAL', catalog_id: '12345')
      intent = described_class.new(params: params)
      expect(intent.send(:catalog_id)).to eq('12345')
    end

    it 'resolves item from catalog_items when catalog item exists by id' do
      items = create_service_items(visibility: :published, size: 1)
      catalog_id = items.first.id
      params = partial_form_fallback_params(catalog_id: catalog_id)
      intent = described_class.new(params: params)
      expect(intent.send(:item)).to eq(items.first)
    end

    it 'returns nil for item when catalog item does not exist' do
      params = partial_form_fallback_params(catalog_id: 999_999)
      intent = described_class.new(params: params)
      expect(intent.send(:item)).to be_nil
    end
  end
end
