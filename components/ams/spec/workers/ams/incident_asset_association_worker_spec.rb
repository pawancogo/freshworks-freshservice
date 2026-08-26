# frozen_string_literal: true

module Ams
  RSpec.describe Ams::IncidentAssetAssociationWorker do
    include Cmdb::ProductHelper
    include Cmdb::CmdbTestHelper
    include ::Ticket::TicketsTestHelper

    it { is_expected.to be_processed_in :ams_asset_sync }

    let(:asset) do
      create_config_item_list_without_call_back(1, {ci_type_id: @account.ci_types.services.id, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], requester_id: @agent.id})[0]
    end

    let(:ticket) { create_ticket(status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Open"), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]) }

    describe '#calling IncidentAssociationWorker' do
      it 'should call TicketAssetAssociationService with a valid ticket_id' do
        asset_hash = { ids: [asset.id], detach: false }
        expect(Ams::TicketAssetAssociationService).to receive(:call).with(ticket: ticket, params: asset_hash).and_call_original
        described_class.new.perform({
                                      ticket_id: ticket.id , assets: asset_hash
                                    })
      end

      it 'should not call TicketAssetAssociationService without a valid ticket id' do
        asset_hash = { ids: [asset.id], detach: false }
        expect(Ams::TicketAssetAssociationService).not_to receive(:call).with(ticket: ticket, params: asset_hash).and_call_original
        described_class.new.perform({
                                      ticket_id: Faker::Number.number(digits: 8) , assets: asset_hash
                                    })
      end
    end
  end
end
