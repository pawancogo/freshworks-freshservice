# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::Tickets::ShowService do
  include TicketHelper

  before(:each) do
    @account = Account.current
    @account.make_current
    create_dummy_customer.make_current
  end

  describe '#call' do
    describe 'd42_inventory_list' do
      let(:ticket) { create_ticket }

      context 'when ticket is not a loaner service request' do
        it 'returns d42_inventory_list from the ticket device42_cmdb_requests' do
          req1 = double('cmdb_request', item_id: 101, item_type: 1)
          req2 = double('cmdb_request', item_id: 102, item_type: 3)
          allow(ticket).to receive(:loaner_service_request?).and_return(false)
          allow(ticket).to receive(:device42_cmdb_requests).and_return([req1, req2])

          result = described_class.call(ticket: ticket)

          expect(result[:ticket][:d42_inventory_list]).to eq(
            [{ id: 101, item_type: 1 }, { id: 102, item_type: 3 }]
          )
        end

        it 'returns empty array when ticket has no device42_cmdb_requests' do
          allow(ticket).to receive(:loaner_service_request?).and_return(false)
          allow(ticket).to receive(:device42_cmdb_requests).and_return([])

          result = described_class.call(ticket: ticket)

          expect(result[:ticket][:d42_inventory_list]).to eq([])
        end
      end

      context 'when ticket is a loaner service request' do
        # Stub blueprint-accessed associations so as_blueprint does not raise when
        # it treats the ticket as a loaner (associated_assets, requested_catalog_items.first.config_items, loaned_assets, etc.).
        def stub_loaner_ticket_for_blueprint(ticket, loaner_item)
          relation_double = double('requested_catalog_items_relation')
          allow(relation_double).to receive(:exclude_archived_ws).with(anything).and_return(relation_double)
          allow(relation_double).to receive(:first).and_return(loaner_item)
          allow(ticket).to receive(:requested_catalog_items).and_return(relation_double)
          allow(ticket).to receive(:loaned_assets).and_return(double('loaned_assets', exclude_archived_ws: []))
          if loaner_item
            config_items_relation = double('config_items', exclude_archived_ws: double(as_json: []), as_json: [])
            allow(loaner_item).to receive(:config_items).and_return(config_items_relation)
          end
        end

        it 'returns d42_inventory_list from the requested loaner item device42_cmdb_requests' do
          loaner_item = double('requested_loaner_item')
          req1 = double('cmdb_request', item_id: 201, item_type: 1)
          req2 = double('cmdb_request', item_id: 202, item_type: 2)
          allow(ticket).to receive(:loaner_service_request?).and_return(true)
          allow(ticket).to receive(:get_requested_loaner_item).and_return(loaner_item)
          allow(loaner_item).to receive(:device42_cmdb_requests).and_return([req1, req2])
          stub_loaner_ticket_for_blueprint(ticket, loaner_item)

          result = described_class.call(ticket: ticket)

          expect(result[:ticket][:d42_inventory_list]).to eq(
            [{ id: 201, item_type: 1 }, { id: 202, item_type: 2 }]
          )
        end

        it 'returns empty array when get_requested_loaner_item is nil' do
          stub_loaner_ticket_for_blueprint(ticket, double('loaner_item', config_items: []))
          allow(ticket).to receive(:loaner_service_request?).and_return(true)
          allow(ticket).to receive(:get_requested_loaner_item).and_return(nil)

          result = described_class.call(ticket: ticket)

          expect(result[:ticket][:d42_inventory_list]).to eq([])
        end

        it 'returns empty array when loaner item has no device42_cmdb_requests' do
          loaner_item = double('requested_loaner_item', device42_cmdb_requests: [])
          allow(ticket).to receive(:loaner_service_request?).and_return(true)
          allow(ticket).to receive(:get_requested_loaner_item).and_return(loaner_item)
          stub_loaner_ticket_for_blueprint(ticket, loaner_item)

          result = described_class.call(ticket: ticket)

          expect(result[:ticket][:d42_inventory_list]).to eq([])
        end
      end
    end
  end
end
