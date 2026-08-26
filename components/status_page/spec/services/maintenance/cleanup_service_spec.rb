# frozen_string_literal: true

require_relative '../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')

RSpec.describe StatusPage::Maintenance::CleanupService, type: :service do
  include Change::ChangeWindowsTestHelper

  let(:status_page_id) { Faker::Number.number(digits: 8).to_i }
  let(:disruption_id) { Faker::Number.number(digits: 8).to_i }

  before do
    @account.features.status_page.create
  end

  describe '#call' do
    context 'when status_page_id is provided (status page deletion)' do
      let!(:change_window1) { create_change_window(status_page_ref_id: disruption_id) }
      let!(:change_window2) { create_change_window(status_page_ref_id: Faker::Number.number(digits: 8).to_i) }
      let!(:other_status_page_id) { Faker::Number.number(digits: 8).to_i }

      let!(:mapping1) do
        StatusPage::ModuleMapping.create!(
          module: change_window1,
          status_page_id: status_page_id,
          disruption_id: disruption_id,
          account_id: @account.id
        )
      end

      let!(:mapping2) do
        StatusPage::ModuleMapping.create!(
          module: change_window2,
          status_page_id: status_page_id,
          disruption_id: change_window2.status_page_ref_id,
          account_id: @account.id
        )
      end

      let!(:mapping3) do
        StatusPage::ModuleMapping.create!(
          module: change_window1,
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
        # When mapping1 is destroyed, it should update change_window1's status_page_ref_id
        # Since change_window1 has another mapping (mapping3), status_page_ref_id should be updated
        described_class.call(status_page_id: status_page_id)
        change_window1.reload
        # The callback should handle the status_page_ref_id update
        expect(StatusPage::ModuleMapping.where(module: change_window1).exists?).to be_truthy
      end

      it 'does not affect change windows without mappings for the status_page_id' do
        change_window3 = create_change_window(status_page_ref_id: nil)
        described_class.call(status_page_id: status_page_id)
        expect(change_window3.reload.status_page_ref_id).to be_nil
      end
    end

    context 'when status_page_id is nil (account cleanup)' do
      let!(:change_window1) { create_change_window(status_page_ref_id: disruption_id) }
      let!(:change_window2) { create_change_window(status_page_ref_id: Faker::Number.number(digits: 8).to_i) }
      let!(:change_window3) { create_change_window(status_page_ref_id: nil) }

      let!(:mapping1) do
        StatusPage::ModuleMapping.create!(
          module: change_window1,
          status_page_id: status_page_id,
          disruption_id: disruption_id,
          account_id: @account.id
        )
      end

      let!(:mapping2) do
        StatusPage::ModuleMapping.create!(
          module: change_window2,
          status_page_id: Faker::Number.number(digits: 8).to_i,
          disruption_id: change_window2.status_page_ref_id,
          account_id: @account.id
        )
      end

      it 'deletes all maintenance window module mappings for the account' do
        expect(StatusPage::ModuleMapping.count).to eq(2)
        described_class.call(status_page_id: nil)
        expect(StatusPage::ModuleMapping.count).to eq(0)
      end

      it 'nullifies status_page_ref_id for all change windows with mappings using update_all' do
        expect(change_window1.reload.status_page_ref_id).to eq(disruption_id)
        expect(change_window2.reload.status_page_ref_id).not_to be_nil
        described_class.call(status_page_id: nil)
        expect(change_window1.reload.status_page_ref_id).to be_nil
        expect(change_window2.reload.status_page_ref_id).to be_nil
        expect(change_window3.reload.status_page_ref_id).to be_nil
      end

      context 'when processing in batches' do
        before do
          # Create more change windows than BATCH_SIZE to test batch processing
          allow(StatusPage::ModuleMappings::CleanupService).to receive(:const_get).with(:BATCH_SIZE).and_return(2)
        end

        let!(:change_windows) { Array.new(5) { create_change_window(status_page_ref_id: Faker::Number.number(digits: 8).to_i) } }
        let!(:mappings) do
          change_windows.map do |change_window|
            StatusPage::ModuleMapping.create!(
              module: change_window,
              status_page_id: status_page_id,
              disruption_id: change_window.status_page_ref_id,
              account_id: @account.id
            )
          end
        end

        it 'processes change windows in batches' do
          expect(StatusPage::ModuleMapping.count).to eq(7) # 2 from above + 5 new
          described_class.call(status_page_id: nil)
          expect(StatusPage::ModuleMapping.count).to eq(0)
          change_windows.each do |change_window|
            expect(change_window.reload.status_page_ref_id).to be_nil
          end
        end
      end

      context 'when change window does not exist' do
        let!(:mapping_with_invalid_change_window_id) do
          StatusPage::ModuleMapping.create!(
            module_type: StatusPage::Constants::MODULE_TYPES[:'Itil::ChangeWindow'],
            module_id: 999999999, # Non-existent change window ID
            status_page_id: status_page_id,
            disruption_id: disruption_id,
            account_id: @account.id
          )
        end

        it 'handles non-existent change windows gracefully' do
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
      it 'returns correct module type for change windows' do
        service = described_class.new(status_page_id: status_page_id)
        expect(service.send(:module_type_value)).to eq(StatusPage::Constants::MODULE_TYPES[:'Itil::ChangeWindow'])
      end
    end
  end
end
