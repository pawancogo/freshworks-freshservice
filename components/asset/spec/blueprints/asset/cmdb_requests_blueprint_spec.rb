# frozen_string_literal: true

require 'rails_helper'

describe Asset::CmdbRequestsBlueprint do
  include Cmdb::CmdbTestHelper
  include TicketHelper

  describe 'it will fetch quantity from Cmdb::Request' do
    let(:ticket) { create_ticket(ticket_type: 'Service Request') }
    let(:asset) do
      create_config_item(
        name: 'Logitech Mouse',
        ci_type_id: @account.ci_types.consumable.id,
        level_field_attributes: {
          "quantity_#{@account.ci_types.consumable.id}" => quantity
        }
      )
    end
    let(:quantity) { Faker::Number.number(digits: 2) }

    context 'when a matching Cmdb::Request exists' do
      let!(:cmdb_request) do
        Cmdb::Request.create!(requestable_id: ticket.id, item_id: asset.id, Cmdb::Request.quantity_field => quantity)
      end

      it 'renders the correct quantity using blueprint' do
        rendered = Asset::CmdbRequestsBlueprint.render_as_hash(cmdb_request, view: :cmdb_request)
        expect(rendered[:quantity]).to eq(quantity)
      end

      it 'returns the correct quantity using transformer' do
        cmdb_requests_item = { asset.id => cmdb_request }
        result_hash = {}
        result = Asset::CmdbRequestTransformer.transform(result_hash, asset, cmdb_requests_item: cmdb_requests_item)
        expect(result[:quantity]).to eq(quantity)
      end
    end

    context 'when no matching Cmdb::Request exists' do
      it 'returns nil from transformer' do
        cmdb_requests_item = {}
        result_hash = {}
        result = Asset::CmdbRequestTransformer.transform(result_hash, asset, cmdb_requests_item: cmdb_requests_item)
        expect(result[:quantity]).to be_nil
      end
    end
  end
end
