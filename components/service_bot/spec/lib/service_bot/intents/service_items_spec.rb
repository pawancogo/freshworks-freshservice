# frozen_string_literal: true

require 'rails_helper'
require_relative '../freddy_callback_handlers/service_items_params_helpers.rb'
RSpec.describe ServiceBot::Intents::ServiceItems do
  include ServiceItemsParamsHelpers
  include Catalog::ItemHelper

  describe '#process' do
    context 'when impacted_by_acl' do
      it 'returns fewer than passed items' do
        add_new_user(@account).make_current
        size = 2
        item_params = service_item_params(visibility: :draft, size: size)[:responses][0]
        expect(ServiceBot::Intents::ServiceItems.new(item_params).process.length < size).to be(true)
      end
    end

    context 'when not impacted by acl' do
      it 'returns same number of items as passed ids' do
        @agent.make_current
        size = 2
        item_params = service_item_params(visibility: :published, size: size)[:responses][0]
        expect(ServiceBot::Intents::ServiceItems.new(item_params).process.length).to eq(size)
      end
    end
  end
end
