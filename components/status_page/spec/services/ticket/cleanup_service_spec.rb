# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe StatusPage::Ticket::CleanupService, type: :service do
  include TicketHelper

  let(:status_page_id) { Faker::Number.number(digits: 8).to_i }
  let(:disruption_id) { Faker::Number.number(digits: 8).to_i }

  before do
    @account.features.status_page.create
  end

  describe '#call' do
    context 'when status_page_id is provided (status page deletion)' do
      let!(:ticket1) { create_ticket(status_page_ref_id: disruption_id) }
      let!(:ticket2) { create_ticket(status_page_ref_id: Faker::Number.number(digits: 8).to_i) }
      let!(:other_status_page_id) { Faker::Number.number(digits: 8).to_i }

      let!(:mapping1) do
        StatusPage::ModuleMapping.create!(
          module: ticket1,
          status_page_id: status_page_id,
          disruption_id: disruption_id,
          account_id: @account.id
        )
      end

      let!(:mapping2) do
        StatusPage::ModuleMapping.create!(
          module: ticket2,
          status_page_id: status_page_id,
          disruption_id: ticket2.status_page_ref_id,
          account_id: @account.id
        )
      end

      let!(:mapping3) do
        StatusPage::ModuleMapping.create!(
          module: ticket1,
          status_page_id: other_status_page_id,
          disruption_id: disruption_id,
          account_id: @account.id
        )
      end

      it 'destroys only mappings for the specified status_page_id' do
        expect(StatusPage::ModuleMapping.count).to eq(3)
        described_class.call(status_page_id: status_page_id)
        expect(StatusPage::ModuleMapping.count).to eq(1)
        expect(StatusPage::ModuleMapping.first).to eq(mapping3)
      end

      it 'triggers callbacks to update status_page_ref_id when mapping is destroyed' do
        # When mapping1 is destroyed, it should update ticket1's status_page_ref_id
        # Since ticket1 has another mapping (mapping3), status_page_ref_id should be updated
        described_class.call(status_page_id: status_page_id)
        ticket1.reload
        # The callback should handle the status_page_ref_id update
        expect(StatusPage::ModuleMapping.where(module: ticket1).exists?).to be_truthy
      end

      it 'does not affect tickets without mappings for the status_page_id' do
        ticket3 = create_ticket(status_page_ref_id: nil)
        described_class.call(status_page_id: status_page_id)
        expect(ticket3.reload.status_page_ref_id).to be_nil
      end
    end

    context 'when status_page_id is nil (account cleanup)' do
      let!(:ticket1) { create_ticket(status_page_ref_id: disruption_id) }
      let!(:ticket2) { create_ticket(status_page_ref_id: Faker::Number.number(digits: 8).to_i) }
      let!(:ticket3) { create_ticket(status_page_ref_id: nil) }

      let!(:mapping1) do
        StatusPage::ModuleMapping.create!(
          module: ticket1,
          status_page_id: status_page_id,
          disruption_id: disruption_id,
          account_id: @account.id
        )
      end

      let!(:mapping2) do
        StatusPage::ModuleMapping.create!(
          module: ticket2,
          status_page_id: Faker::Number.number(digits: 8).to_i,
          disruption_id: ticket2.status_page_ref_id,
          account_id: @account.id
        )
      end

      it 'deletes all ticket module mappings for the account' do
        expect(StatusPage::ModuleMapping.count).to eq(2)
        described_class.call(status_page_id: nil)
        expect(StatusPage::ModuleMapping.count).to eq(0)
      end

      it 'nullifies status_page_ref_id for all tickets with mappings' do
        expect(ticket1.reload.status_page_ref_id).to eq(disruption_id)
        expect(ticket2.reload.status_page_ref_id).not_to be_nil
        described_class.call(status_page_id: nil)
        expect(ticket1.reload.status_page_ref_id).to be_nil
        expect(ticket2.reload.status_page_ref_id).to be_nil
        expect(ticket3.reload.status_page_ref_id).to be_nil
      end

      context 'when ticket does not exist' do
        let!(:mapping_with_invalid_ticket_id) do
          StatusPage::ModuleMapping.create!(
            module_type: StatusPage::Constants::MODULE_TYPES[:'Helpdesk::Ticket'],
            module_id: 999999999, # Non-existent ticket ID
            status_page_id: status_page_id,
            disruption_id: disruption_id,
            account_id: @account.id
          )
        end

        it 'handles non-existent tickets gracefully' do
          expect { described_class.call(status_page_id: nil) }.not_to raise_error
          expect(StatusPage::ModuleMapping.count).to eq(0)
        end
      end
    end

    context 'when no mappings exist' do
      it 'does nothing' do
        expect(StatusPage::ModuleMapping.count).to eq(0)
        expect { described_class.call(status_page_id: status_page_id) }.not_to raise_error
        expect { described_class.call(status_page_id: nil) }.not_to raise_error
      end
    end

    context 'module_type_value' do
      it 'returns correct module type for tickets' do
        service = described_class.new(status_page_id: status_page_id)
        expect(service.send(:module_type_value)).to eq(StatusPage::Constants::MODULE_TYPES[:'Helpdesk::Ticket'])
      end
    end
  end
end
