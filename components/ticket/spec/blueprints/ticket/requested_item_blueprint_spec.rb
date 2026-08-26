# frozen_string_literal: true

require_relative '../../spec_helper'

describe ::Ticket::RequestedItemBlueprint, type: :blueprint do
  include Ticket::RequestedItemsTestHelper
  include Catalog::ItemHelper

  before_all do
    @category = create_service_category
    @service_request = get_ticket(create_service_request)
    @item = create_service_item(@category.id)
    @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
    @requested_item.build_requested_item_value(account_id: @requested_item.account_id).save!
  end

  describe 'view: central_heavy_fields' do
    context 'when esm_agent_checklist feature is enabled' do
      before do
        allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
      end

      it 'includes checklist_id and checklist_status in the response' do
        @requested_item.update!(checklist_id: 'template-123', checklist_status: :checklist_matched)
        result = described_class.render_as_hash(@requested_item.reload, view: :central_heavy_fields)
        expect(result).to have_key(:checklist_id)
        expect(result).to have_key(:checklist_status)
        expect(result[:checklist_id]).to eq('template-123')
        expect(result[:checklist_status]).to eq(
          { id: Catalog::RequestedItem.checklist_statuses['checklist_matched'], name: 'checklist_matched' }
        )
      end
    end

    context 'when esm_agent_checklist feature is disabled' do
      before do
        allow(Account.current).to receive(:esm_agent_checklist?).and_return(false)
      end

      it 'does not include checklist_id or checklist_status in the response' do
        result = described_class.render_as_hash(@requested_item, view: :central_heavy_fields)
        expect(result).not_to have_key(:checklist_id)
        expect(result).not_to have_key(:checklist_status)
      end
    end
  end
end
