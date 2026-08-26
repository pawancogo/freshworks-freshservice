# frozen_string_literal: true
require 'rails_helper'

RSpec.describe RequestedItemEsUpdate, type: :worker do
  include PushToCentralHelper
  include Catalog::ItemHelper

  describe '#perform' do
    context 'Sends Requested items to Elasticsearch and Central' do
      it 'Same UUID for central and search payloads' do
        category = create_service_category
        item = create_service_item(category.id)
        service_request = create_service_request
        requested_item_value(item, service_request)
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          RequestedItemEsUpdate.new.perform({item_id: item.id})
          req_item_search_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('requested_item_update') }[0]['args'][0]['uuid']
          req_item_central_payload = central_v2_payload('requested_item_update')[:payload]
          expect(req_item_central_payload[:uuid]).to eq(req_item_search_uuid)
        end
      end
    end
  end
end
