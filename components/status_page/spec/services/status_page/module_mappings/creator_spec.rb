# frozen_string_literal: true

require_relative '../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')

RSpec.describe StatusPage::ModuleMappings::Creator, type: :service do
  include TicketHelper
  include Change::ChangeWindowsTestHelper

  let(:status_page_id) { Faker::Number.number(digits: 8).to_i }
  let(:disruption_id) { Faker::Number.number(digits: 8).to_i }
  let(:ticket) { create_ticket }
  let(:change_window) { create_change_window }

  before do
    @account.features.status_page.create
  end

  describe '#initialize' do
    it 'sets source, status_page_id, and disruption_id' do
      service = described_class.new(
        source: ticket,
        status_page_id: status_page_id,
        disruption_id: disruption_id
      )
      expect(service.send(:source)).to eq(ticket)
      expect(service.send(:status_page_id)).to eq(status_page_id)
      expect(service.send(:disruption_id)).to eq(disruption_id)
    end
  end

  describe '#call' do
    context 'when creating a new mapping' do
      context 'with ticket' do
        it 'creates a new module mapping' do
          expect do
            described_class.call(
              source: ticket,
              status_page_id: status_page_id,
              disruption_id: disruption_id
            )
          end.to change(StatusPage::ModuleMapping, :count).by(1)
        end

        it 'creates mapping with correct attributes' do
          described_class.call(
            source: ticket,
            status_page_id: status_page_id,
            disruption_id: disruption_id
          )
          mapping = StatusPage::ModuleMapping.last
          expect(mapping.module).to eq(ticket)
          expect(mapping.module_type).to eq('Helpdesk::Ticket')
          expect(mapping.status_page_id).to eq(status_page_id)
          expect(mapping.disruption_id).to eq(disruption_id)
          expect(mapping.account_id).to eq(@account.id)
        end

        it 'returns true when creation succeeds' do
          result = described_class.call(
            source: ticket,
            status_page_id: status_page_id,
            disruption_id: disruption_id
          )
          expect(result).to be_truthy
        end
      end

      context 'with change window' do
        it 'creates a new module mapping' do
          expect do
            described_class.call(
              source: change_window,
              status_page_id: status_page_id,
              disruption_id: disruption_id
            )
          end.to change(StatusPage::ModuleMapping, :count).by(1)
        end

        it 'creates mapping with correct attributes' do
          described_class.call(
            source: change_window,
            status_page_id: status_page_id,
            disruption_id: disruption_id
          )
          mapping = StatusPage::ModuleMapping.last
          expect(mapping.module).to eq(change_window)
          expect(mapping.module_type).to eq('Itil::ChangeWindow')
          expect(mapping.status_page_id).to eq(status_page_id)
          expect(mapping.disruption_id).to eq(disruption_id)
          expect(mapping.account_id).to eq(@account.id)
        end
      end
    end

    context 'when updating an existing mapping' do
      let!(:existing_mapping) do
        StatusPage::ModuleMapping.create!(
          module: ticket,
          status_page_id: status_page_id,
          disruption_id: Faker::Number.number(digits: 8).to_i,
          account_id: @account.id
        )
      end

      it 'does not create a new mapping' do
        expect do
          described_class.call(
            source: ticket,
            status_page_id: status_page_id,
            disruption_id: disruption_id
          )
        end.not_to change(StatusPage::ModuleMapping, :count)
      end

      it 'updates disruption_id on existing mapping' do
        old_disruption_id = existing_mapping.disruption_id
        expect(old_disruption_id).not_to eq(disruption_id)

        described_class.call(
          source: ticket,
          status_page_id: status_page_id,
          disruption_id: disruption_id
        )

        existing_mapping.reload
        expect(existing_mapping.disruption_id).to eq(disruption_id)
      end

      it 'preserves other mapping attributes' do
        original_id = existing_mapping.id
        original_module_id = existing_mapping.module_id

        described_class.call(
          source: ticket,
          status_page_id: status_page_id,
          disruption_id: disruption_id
        )

        existing_mapping.reload
        expect(existing_mapping.id).to eq(original_id)
        expect(existing_mapping.module_id).to eq(original_module_id)
      end

      it 'returns true when update succeeds' do
        result = described_class.call(
          source: ticket,
          status_page_id: status_page_id,
          disruption_id: disruption_id
        )
        expect(result).to be_truthy
      end
    end

    context 'when mapping save fails' do
      let(:invalid_ticket) { create_ticket }

      it 'merges mapping errors into source errors' do
        # Create an existing mapping
        StatusPage::ModuleMapping.create!(
          module: invalid_ticket,
          status_page_id: status_page_id,
          disruption_id: Faker::Number.number(digits: 8).to_i,
          account_id: @account.id
        )

        # Create a new mapping instance that will fail validation
        # We'll stub find_or_initialize_by to return a new invalid instance
        invalid_mapping = StatusPage::ModuleMapping.new(
          module: invalid_ticket,
          status_page_id: status_page_id,
          disruption_id: disruption_id,
          account_id: nil # This will cause validation failure
        )

        allow(invalid_ticket.status_page_module_mappings).to receive(:find_or_initialize_by)
          .with(status_page_id: status_page_id)
          .and_return(invalid_mapping)

        result = described_class.call(
          source: invalid_ticket,
          status_page_id: status_page_id,
          disruption_id: disruption_id
        )

        expect(result).to be_falsey
        expect(invalid_ticket.errors).not_to be_empty
      end

      it 'returns false when save fails' do
        StatusPage::ModuleMapping.create!(
          module: invalid_ticket,
          status_page_id: status_page_id,
          disruption_id: Faker::Number.number(digits: 8).to_i,
          account_id: @account.id
        )

        invalid_mapping = StatusPage::ModuleMapping.new(
          module: invalid_ticket,
          status_page_id: status_page_id,
          disruption_id: disruption_id,
          account_id: nil # This will cause validation failure
        )

        allow(invalid_ticket.status_page_module_mappings).to receive(:find_or_initialize_by)
          .with(status_page_id: status_page_id)
          .and_return(invalid_mapping)

        result = described_class.call(
          source: invalid_ticket,
          status_page_id: status_page_id,
          disruption_id: disruption_id
        )
        expect(result).to be_falsey
      end
    end

    context 'when source has multiple mappings for different status pages' do
      let!(:mapping1) do
        StatusPage::ModuleMapping.create!(
          module: ticket,
          status_page_id: status_page_id,
          disruption_id: Faker::Number.number(digits: 8).to_i,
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

      it 'updates only the mapping for the specified status_page_id' do
        new_disruption_id = Faker::Number.number(digits: 8).to_i
        described_class.call(
          source: ticket,
          status_page_id: status_page_id,
          disruption_id: new_disruption_id
        )

        mapping1.reload
        mapping2.reload
        expect(mapping1.disruption_id).to eq(new_disruption_id)
        expect(mapping2.disruption_id).not_to eq(new_disruption_id)
      end
    end
  end
end
