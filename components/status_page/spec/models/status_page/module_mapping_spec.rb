# frozen_string_literal: true

require_relative '../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')

RSpec.describe StatusPage::ModuleMapping, type: :model do
  include TicketHelper
  include Change::ChangeWindowsTestHelper

  let(:status_page_id) { Faker::Number.number(digits: 8).to_i }
  let(:disruption_id) { Faker::Number.number(digits: 8).to_i }
  let(:ticket) { create_ticket }
  let(:change_window) { create_change_window }

  before do
    @account.features.status_page.create
  end

  describe 'associations' do
    it { is_expected.to belong_to(:module) }

    it 'belongs to account' do
      mapping = StatusPage::ModuleMapping.new(account_id: @account.id)
      expect(mapping.account_id).to eq(@account.id)
    end
  end

  describe 'validations' do
    it { is_expected.to validate_presence_of(:account_id) }
    it { is_expected.to validate_presence_of(:status_page_id) }
    it { is_expected.to validate_presence_of(:module_id) }
    it { is_expected.to validate_presence_of(:disruption_id) }
    it { is_expected.to validate_presence_of(:module_type) }

    context 'uniqueness validation' do
      let!(:existing_mapping) do
        StatusPage::ModuleMapping.create!(
          module: ticket,
          status_page_id: status_page_id,
          disruption_id: disruption_id,
          account_id: @account.id
        )
      end

      it 'raises error when duplicate mapping is created' do
        duplicate_mapping = StatusPage::ModuleMapping.new(
          module: ticket,
          status_page_id: status_page_id,
          disruption_id: Faker::Number.number(digits: 8).to_i,
          account_id: @account.id
        )
        expect { duplicate_mapping.save! }.to raise_error(ActiveRecord::RecordNotUnique)
      end

      it 'allows different status_page_id for same module' do
        different_status_page_mapping = StatusPage::ModuleMapping.new(
          module: ticket,
          status_page_id: Faker::Number.number(digits: 8).to_i,
          disruption_id: disruption_id,
          account_id: @account.id
        )
        expect(different_status_page_mapping.save).to be_truthy
      end

      it 'allows same status_page_id for different modules' do
        different_ticket = create_ticket
        different_module_mapping = StatusPage::ModuleMapping.new(
          module: different_ticket,
          status_page_id: status_page_id,
          disruption_id: disruption_id,
          account_id: @account.id
        )
        expect(different_module_mapping.save).to be_truthy
      end
    end
  end

  describe 'enums' do
    it 'defines module_type enum' do
      expect(described_class.module_types.keys).to include('Helpdesk::Ticket', 'Itil::ChangeWindow')
    end

    it 'allows setting module_type to Helpdesk::Ticket' do
      mapping = StatusPage::ModuleMapping.new(
        module: ticket,
        status_page_id: status_page_id,
        disruption_id: disruption_id,
        account_id: @account.id,
        module_type: 'Helpdesk::Ticket'
      )
      expect(mapping.module_type).to eq('Helpdesk::Ticket')
    end

    it 'allows setting module_type to Itil::ChangeWindow' do
      mapping = StatusPage::ModuleMapping.new(
        module: change_window,
        status_page_id: status_page_id,
        disruption_id: disruption_id,
        account_id: @account.id,
        module_type: 'Itil::ChangeWindow'
      )
      expect(mapping.module_type).to eq('Itil::ChangeWindow')
    end
  end

  describe 'after_commit callback: sync_status_page_ref_id' do
    context 'on create' do
      context 'when status_page_ref_id is nil' do
        let(:ticket_without_ref) { create_ticket(status_page_ref_id: nil) }

        it 'sets status_page_ref_id to disruption_id' do
          StatusPage::ModuleMapping.create!(
            module: ticket_without_ref,
            status_page_id: status_page_id,
            disruption_id: disruption_id,
            account_id: @account.id
          )
          ticket_without_ref.reload
          expect(ticket_without_ref.status_page_ref_id).to eq(disruption_id)
        end
      end

      context 'when status_page_ref_id is already set' do
        let(:ticket_with_ref) { create_ticket(status_page_ref_id: Faker::Number.number(digits: 8).to_i) }

        it 'does not update status_page_ref_id' do
          original_ref_id = ticket_with_ref.status_page_ref_id
          StatusPage::ModuleMapping.create!(
            module: ticket_with_ref,
            status_page_id: status_page_id,
            disruption_id: disruption_id,
            account_id: @account.id
          )
          ticket_with_ref.reload
          expect(ticket_with_ref.status_page_ref_id).to eq(original_ref_id)
        end
      end

      context 'with change window' do
        let(:change_window_without_ref) { create_change_window(status_page_ref_id: nil) }

        it 'sets status_page_ref_id to disruption_id' do
          StatusPage::ModuleMapping.create!(
            module: change_window_without_ref,
            status_page_id: status_page_id,
            disruption_id: disruption_id,
            account_id: @account.id
          )
          change_window_without_ref.reload
          expect(change_window_without_ref.status_page_ref_id).to eq(disruption_id)
        end
      end
    end

    context 'on update' do
      let!(:mapping) do
        StatusPage::ModuleMapping.create!(
          module: ticket,
          status_page_id: status_page_id,
          disruption_id: disruption_id,
          account_id: @account.id
        )
      end

      context 'when disruption_id changes and old disruption_id matches status_page_ref_id' do
        before do
          ticket.schema_less_ticket.update_column(:long_tc05, disruption_id)
          ticket.reload
        end

        it 'updates status_page_ref_id to new disruption_id' do
          new_disruption_id = Faker::Number.number(digits: 8).to_i
          mapping.update(disruption_id: new_disruption_id)
          ticket.reload
          expect(ticket.reload.status_page_ref_id).to eq(new_disruption_id)
        end
      end

      context 'when disruption_id changes but old disruption_id does not match status_page_ref_id' do
        before do
          # Set a different status_page_ref_id that doesn't match any mapping
          different_ref_id = Faker::Number.number(digits: 8).to_i
          ticket.schema_less_ticket.update_column(:long_tc05, different_ref_id)
          ticket.reload
        end

        it 'does not update status_page_ref_id' do
          original_ref_id = ticket.status_page_ref_id
          new_disruption_id = Faker::Number.number(digits: 8).to_i
          mapping.update(disruption_id: new_disruption_id)
          ticket.reload
          expect(ticket.status_page_ref_id).to eq(original_ref_id)
        end
      end

      context 'when other attributes change' do
        it 'does not update status_page_ref_id' do
          original_ref_id = ticket.status_page_ref_id
          mapping.update(status_page_id: Faker::Number.number(digits: 8).to_i)
          ticket.reload
          expect(ticket.status_page_ref_id).to eq(original_ref_id)
        end
      end
    end

    context 'on destroy' do
      let(:ticket_with_ref) { create_ticket(status_page_ref_id: disruption_id) }
      let!(:mapping1) do
        StatusPage::ModuleMapping.create!(
          module: ticket_with_ref,
          status_page_id: status_page_id,
          disruption_id: disruption_id,
          account_id: @account.id
        )
      end

      context 'when destroyed mapping disruption_id matches status_page_ref_id' do
        context 'when other mappings exist' do
          let(:next_disruption_id) { Faker::Number.number(digits: 8).to_i }
          let!(:mapping2) do
            StatusPage::ModuleMapping.create!(
              module: ticket_with_ref,
              status_page_id: Faker::Number.number(digits: 8).to_i,
              disruption_id: next_disruption_id,
              account_id: @account.id
            )
          end

          it 'updates status_page_ref_id to next available disruption_id' do
            # Ensure ticket's status_page_ref_id matches mapping1's disruption_id
            ticket_with_ref.schema_less_ticket.update_column(:long_tc05, disruption_id)
            ticket_with_ref.reload

            mapping1.destroy
            ticket_with_ref.reload
            expect(ticket_with_ref.status_page_ref_id).to eq(next_disruption_id)
          end
        end

        context 'when no other mappings exist' do
          it 'sets status_page_ref_id to nil' do
            mapping1.destroy
            ticket_with_ref.reload
            expect(ticket_with_ref.status_page_ref_id).to be_nil
          end
        end
      end

      context 'when destroyed mapping disruption_id does not match status_page_ref_id' do
        before do
          different_ref_id = Faker::Number.number(digits: 8).to_i
          ticket_with_ref.schema_less_ticket.update_column(:long_tc05, different_ref_id)
          ticket_with_ref.reload
          # Ensure no other mappings interfere
          StatusPage::ModuleMapping.where(module: ticket_with_ref).where.not(id: mapping1.id).destroy_all
        end

        it 'does not update status_page_ref_id' do
          original_ref_id = ticket_with_ref.status_page_ref_id
          mapping1.destroy
          ticket_with_ref.reload
          expect(ticket_with_ref.status_page_ref_id).to eq(original_ref_id)
        end
      end
    end
  end

  describe 'polymorphic association' do
    it 'can belong to a ticket' do
      mapping = StatusPage::ModuleMapping.create!(
        module: ticket,
        status_page_id: status_page_id,
        disruption_id: disruption_id,
        account_id: @account.id
      )
      expect(mapping.module).to eq(ticket)
      expect(mapping.module_type).to eq('Helpdesk::Ticket')
    end

    it 'can belong to a change window' do
      mapping = StatusPage::ModuleMapping.create!(
        module: change_window,
        status_page_id: status_page_id,
        disruption_id: disruption_id,
        account_id: @account.id
      )
      expect(mapping.module).to eq(change_window)
      expect(mapping.module_type).to eq('Itil::ChangeWindow')
    end
  end

  describe 'table_name and primary_key' do
    it 'uses correct table name' do
      expect(described_class.table_name).to eq('status_page_module_mappings')
    end

    it 'uses id as primary key' do
      # Rails returns primary_key as a string
      expect(described_class.primary_key.to_s).to eq('id')
    end
  end
end
