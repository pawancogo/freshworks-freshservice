# frozen_string_literal: true

require_relative '../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')

RSpec.describe StatusPage::ModuleMappings::Deleter, type: :service do
  include TicketHelper
  include Change::ChangeWindowsTestHelper

  let(:status_page_id) { Faker::Number.number(digits: 8).to_i }
  let(:disruption_id) { Faker::Number.number(digits: 8).to_i }
  let(:ticket) { create_ticket(status_page_ref_id: disruption_id) }
  let(:change_window) { create_change_window(status_page_ref_id: disruption_id) }

  before do
    @account.features.status_page.create
  end

  describe '#initialize' do
    let(:mapping) do
      StatusPage::ModuleMapping.create!(
        module: ticket,
        status_page_id: status_page_id,
        disruption_id: disruption_id,
        account_id: @account.id
      )
    end

    it 'sets source and mapping when both are provided' do
      service = described_class.new(source: ticket, mapping: mapping)
      expect(service.send(:source)).to eq(ticket)
      expect(service.send(:mapping)).to eq(mapping)
    end

    it 'sets source and mapping to nil when mapping is not provided' do
      service = described_class.new(source: ticket, mapping: nil)
      expect(service.send(:source)).to eq(ticket)
      expect(service.send(:mapping)).to be_nil
    end
  end

  describe '#call' do
    context 'when mapping is provided (single mapping deletion)' do
      let!(:mapping) do
        StatusPage::ModuleMapping.create!(
          module: ticket,
          status_page_id: status_page_id,
          disruption_id: disruption_id,
          account_id: @account.id
        )
      end

      let!(:other_mapping) do
        StatusPage::ModuleMapping.create!(
          module: ticket,
          status_page_id: Faker::Number.number(digits: 8).to_i,
          disruption_id: Faker::Number.number(digits: 8).to_i,
          account_id: @account.id
        )
      end

      it 'destroys only the specified mapping' do
        expect(StatusPage::ModuleMapping.where(module: ticket).count).to eq(2)
        described_class.call(source: ticket, mapping: mapping)
        expect(StatusPage::ModuleMapping.where(module: ticket).count).to eq(1)
        expect(StatusPage::ModuleMapping.where(module: ticket).first).to eq(other_mapping)
      end

      it 'triggers callbacks when destroying mapping' do
        # The callback should update status_page_ref_id if needed
        described_class.call(source: ticket, mapping: mapping)
        ticket.reload
        # Since other_mapping exists, status_page_ref_id should be updated by callback
        expect(StatusPage::ModuleMapping.where(module: ticket).exists?).to be_truthy
      end

      it 'does not affect other mappings' do
        other_ticket = create_ticket(status_page_ref_id: Faker::Number.number(digits: 8).to_i)
        other_ticket_mapping = StatusPage::ModuleMapping.create!(
          module: other_ticket,
          status_page_id: status_page_id,
          disruption_id: other_ticket.status_page_ref_id,
          account_id: @account.id
        )

        described_class.call(source: ticket, mapping: mapping)
        expect(other_ticket_mapping.reload).to be_present
      end

      context 'with change window' do
        let!(:change_window_mapping) do
          StatusPage::ModuleMapping.create!(
            module: change_window,
            status_page_id: status_page_id,
            disruption_id: disruption_id,
            account_id: @account.id
          )
        end

        it 'destroys the specified mapping' do
          expect do
            described_class.call(source: change_window, mapping: change_window_mapping)
          end.to change(StatusPage::ModuleMapping, :count).by(-1)
          expect(StatusPage::ModuleMapping.find_by(id: change_window_mapping.id)).to be_nil
        end
      end
    end

    context 'when mapping is nil (delete all mappings for source)' do
      let!(:mapping1) do
        StatusPage::ModuleMapping.create!(
          module: ticket,
          status_page_id: status_page_id,
          disruption_id: disruption_id,
          account_id: @account.id
        )
      end

      let!(:mapping2) do
        StatusPage::ModuleMapping.create!(
          module: ticket,
          status_page_id: Faker::Number.number(digits: 8).to_i,
          disruption_id: Faker::Number.number(digits: 8).to_i,
          account_id: @account.id
        )
      end

      let!(:other_ticket_mapping) do
        other_ticket = create_ticket(status_page_ref_id: Faker::Number.number(digits: 8).to_i)
        StatusPage::ModuleMapping.create!(
          module: other_ticket,
          status_page_id: status_page_id,
          disruption_id: other_ticket.status_page_ref_id,
          account_id: @account.id
        )
      end

      it 'deletes all mappings for the source' do
        expect(StatusPage::ModuleMapping.where(module: ticket).count).to eq(2)
        described_class.call(source: ticket, mapping: nil)
        expect(StatusPage::ModuleMapping.where(module: ticket).count).to eq(0)
      end

      it 'does not delete mappings for other sources' do
        expect do
          described_class.call(source: ticket, mapping: nil)
        end.to change(StatusPage::ModuleMapping, :count).by(-2)
        expect(other_ticket_mapping.reload).to be_present
      end

      it 'nullifies status_page_ref_id for the source' do
        expect(ticket.status_page_ref_id).to eq(disruption_id)
        described_class.call(source: ticket, mapping: nil)
        ticket.reload
        expect(ticket.status_page_ref_id).to be_nil
      end

      it 'uses delete_all to bypass callbacks' do
        # Verify delete_all is called (bypasses callbacks)
        association = ticket.status_page_module_mappings
        expect(association).to receive(:delete_all).and_call_original
        described_class.call(source: ticket, mapping: nil)
      end

      context 'with change window' do
        let!(:change_window_mapping1) do
          StatusPage::ModuleMapping.create!(
            module: change_window,
            status_page_id: status_page_id,
            disruption_id: disruption_id,
            account_id: @account.id
          )
        end

        let!(:change_window_mapping2) do
          StatusPage::ModuleMapping.create!(
            module: change_window,
            status_page_id: Faker::Number.number(digits: 8).to_i,
            disruption_id: Faker::Number.number(digits: 8).to_i,
            account_id: @account.id
          )
        end

        it 'deletes all mappings for the change window' do
          expect(StatusPage::ModuleMapping.where(module: change_window).count).to eq(2)
          described_class.call(source: change_window, mapping: nil)
          expect(StatusPage::ModuleMapping.where(module: change_window).count).to eq(0)
        end

        it 'nullifies status_page_ref_id for the change window' do
          expect(change_window.status_page_ref_id).to eq(disruption_id)
          described_class.call(source: change_window, mapping: nil)
          change_window.reload
          expect(change_window.status_page_ref_id).to be_nil
        end
      end
    end

    context 'when source has no mappings' do
      let(:ticket_without_mappings) { create_ticket(status_page_ref_id: disruption_id) }

      it 'does not raise an error' do
        expect do
          described_class.call(source: ticket_without_mappings, mapping: nil)
        end.not_to raise_error
      end

      it 'nullifies status_page_ref_id' do
        expect(ticket_without_mappings.status_page_ref_id).to eq(disruption_id)
        described_class.call(source: ticket_without_mappings, mapping: nil)
        ticket_without_mappings.reload
        expect(ticket_without_mappings.status_page_ref_id).to be_nil
      end
    end
  end
end
