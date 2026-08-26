# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Catalog::RequestedItem, 'checklist', type: :model do

  include Ticket::RequestedItemsTestHelper
  include Catalog::ItemHelper
  include AttachmentHelper

  before_all do
    @category = create_service_category
    @service_request = get_ticket(create_service_request)
  end

  describe '#checklist_status_for_central' do
    it 'returns id and name hash using class checklist_statuses' do
      item = create_service_item(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      requested_item.update!(checklist_status: :rule_evaluation_pending)
      expect(requested_item.checklist_status_for_central).to eq(
        { id: Catalog::RequestedItem.checklist_statuses['rule_evaluation_pending'], name: 'rule_evaluation_pending' }
      )
    end

    it 'returns no_checklist id and name when checklist_status is no_checklist' do
      item = create_service_item(@category.id)
      requested_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      requested_item.update!(checklist_status: :no_checklist)
      expect(requested_item.checklist_status_for_central).to eq(
        { id: 0, name: 'no_checklist' }
      )
    end
  end

  context '#set_checklist_attributes' do
    let(:item_with_checklist) { create_service_item(@category.id, has_checklist: true) }
    let(:item_without_checklist) { create_service_item(@category.id, has_checklist: false) }

    before do
      allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
    end

    it 'sets checklist_status to rule_evaluation_pending when item has a checklist' do
      requested_item = Catalog::RequestedItem.create!(service_request_id: @service_request.id, account_id: @account.id, item: item_with_checklist)
      expect(requested_item.checklist_status).to eq('rule_evaluation_pending')
    end

    it 'sets checklist_status to no_checklist when item has no checklist' do
      requested_item = Catalog::RequestedItem.create!(service_request_id: @service_request.id, account_id: @account.id, item: item_without_checklist)
      expect(requested_item.checklist_status).to eq('no_checklist')
    end
  end

  describe 'checklist callbacks and validations' do
    let(:fulfilled_stage) { Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:fulfilled] }
    let(:requested_stage) { Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested] }

    before do
      allow_any_instance_of(Catalog::RequestedItem).to receive(:update_service_request_data_for_reports)
      allow_any_instance_of(Catalog::RequestedItem).to receive(:notify_stage_change)
      allow_any_instance_of(Catalog::RequestedItem).to receive(:trigger_observer)
      allow_any_instance_of(Catalog::RequestedItem).to receive(:trigger_create_observer)
      allow_any_instance_of(Catalog::RequestedItem).to receive(:update_ticket_es_index)
      allow_any_instance_of(Catalog::RequestedItem).to receive(:update_model_changes)
      allow_any_instance_of(Catalog::RequestedItem).to receive(:send_freddy_feedback)
      allow_any_instance_of(Catalog::RequestedItem).to receive(:auto_generate_document)
    end

    describe '#set_checklist_attributes (before_create callback)' do
      context 'when esm_agent_checklist? is disabled' do
        before { allow(Account.current).to receive(:esm_agent_checklist?).and_return(false) }

        it 'does not change checklist_status from default' do
          item = create_service_item(@category.id, has_checklist: true)
          ri = create_catalog_requested_item(@service_request.id, item.id, 1)
          expect(ri.reload.checklist_status).to eq('no_checklist')
        end
      end

      context 'when esm_agent_checklist? is enabled' do
        before { allow(Account.current).to receive(:esm_agent_checklist?).and_return(true) }

        it 'sets checklist_status to rule_evaluation_pending when item has_checklist is true' do
          item = create_service_item(@category.id, has_checklist: true)
          ri = create_catalog_requested_item(@service_request.id, item.id, 1)
          expect(ri.reload.checklist_status).to eq('rule_evaluation_pending')
        end

        it 'sets checklist_status to no_checklist when item has_checklist is false' do
          item = create_service_item(@category.id, has_checklist: false)
          ri = create_catalog_requested_item(@service_request.id, item.id, 1)
          expect(ri.reload.checklist_status).to eq('no_checklist')
        end
      end
    end

    describe '#reset_checklist_id (before_save, if checklist_status_changed?)' do
      let(:item) { create_service_item(@category.id) }
      let(:ri) { create_catalog_requested_item(@service_request.id, item.id, 1) }

      it 'does not reset checklist_id when checklist_status changes to checklist_matched' do
        ri.update_columns(checklist_id: 'test-checklist-123', checklist_status: Catalog::RequestedItem.checklist_statuses[:no_checklist])
        ri.reload
        ri.checklist_status = :checklist_matched
        ri.save!
        expect(ri.reload.checklist_id).to eq('test-checklist-123')
      end

      it 'resets checklist_id to nil when checklist_status changes to non-matched value' do
        ri.update_columns(checklist_id: 'test-checklist-123', checklist_status: Catalog::RequestedItem.checklist_statuses[:checklist_matched])
        ri.reload
        ri.checklist_status = :no_checklist_matched
        ri.save!
        expect(ri.reload.checklist_id).to be_nil
      end
    end

    describe '#send_checklist_status_rts_event (after_commit on :update)' do
      let(:item) { create_service_item(@category.id) }
      let(:ri) { create_catalog_requested_item(@service_request.id, item.id, 1) }
      let(:rts_sender_instance) { instance_double(Rts::Sender) }

      before do
        ri.update_columns(checklist_status: Catalog::RequestedItem.checklist_statuses[:no_checklist])
        ri.reload
      end

      context 'when esm_agent_checklist? is disabled' do
        it 'does not call Rts::Sender' do
          allow(Account.current).to receive(:esm_agent_checklist?).and_return(false)
          expect(Rts::Sender).not_to receive(:new)
          ri.update!(checklist_status: :checklist_matched)
        end
      end

      context 'when esm_agent_checklist? is enabled' do
        before { allow(Account.current).to receive(:esm_agent_checklist?).and_return(true) }

        it 'calls Rts::Sender with correct payload when checklist_status changes' do
          expected_channel = "#{DocumentGenerator::Constants::RTS_DOCUMENT_CHANNEL_NAME}#{ri.service_request.display_id}"
          expect(Rts::Sender).to receive(:new).with(
            context: hash_including(channel_name: expected_channel),
            message: hash_including(
              payload: hash_including(
                event_type: 'checklist_status',
                data: hash_including(
                  checklist_status: 'checklist_matched',
                  requested_item_id: ri.id
                )
              )
            )
          ).and_return(rts_sender_instance)
          expect(rts_sender_instance).to receive(:call)
          ri.update!(checklist_status: :checklist_matched)
        end

        it 'rescues and logs error when Rts::Sender raises' do
          allow(Rts::Sender).to receive(:new).and_raise(StandardError, 'RTS connection failed')
          expect(Rails.logger).to receive(:error)
          expect { ri.update!(checklist_status: :checklist_matched) }.not_to raise_error
        end
      end
    end

    describe '#checklist_completed?' do
      let(:item) { create_service_item(@category.id, has_checklist: true) }
      let(:ri) { create_catalog_requested_item(@service_request.id, item.id, 1) }

      context 'when esm_agent_checklist? is disabled' do
        before { allow(Account.current).to receive(:esm_agent_checklist?).and_return(false) }

        it 'returns true regardless of checklist state' do
          ri.update_columns(checklist_status: Catalog::RequestedItem.checklist_statuses[:rule_evaluation_pending])
          ri.reload
          expect(ri.checklist_completed?).to be true
        end
      end

      context 'when esm_agent_checklist? is enabled' do
        before { allow(Account.current).to receive(:esm_agent_checklist?).and_return(true) }

        it 'returns false when rule_evaluation_pending' do
          ri.update_columns(checklist_status: Catalog::RequestedItem.checklist_statuses[:rule_evaluation_pending])
          ri.reload
          expect(ri.checklist_completed?).to be false
        end

        it 'returns true when checklist is not matched' do
          ri.update_columns(checklist_status: Catalog::RequestedItem.checklist_statuses[:no_checklist_matched])
          ri.reload
          expect(ri.checklist_completed?).to be true
        end

        it 'returns true when checklist_id is blank' do
          ri.update_columns(checklist_status: Catalog::RequestedItem.checklist_statuses[:checklist_matched], checklist_id: nil)
          ri.reload
          expect(ri.checklist_completed?).to be true
        end

        it 'returns true when all mandatory items are checked' do
          ri.update_columns(checklist_status: Catalog::RequestedItem.checklist_statuses[:checklist_matched], checklist_id: 'cl-456')
          ri.reload
          allow(TaskManagement::Service).to receive(:all_mandatory_checked?).with(checklist_id: 'cl-456').and_return(true)
          expect(ri.checklist_completed?).to be true
        end

        it 'returns false when not all mandatory items are checked' do
          ri.update_columns(checklist_status: Catalog::RequestedItem.checklist_statuses[:checklist_matched], checklist_id: 'cl-456')
          ri.reload
          allow(TaskManagement::Service).to receive(:all_mandatory_checked?).with(checklist_id: 'cl-456').and_return(false)
          expect(ri.checklist_completed?).to be false
        end

        it 'returns true when no_checklist status' do
          ri.update_columns(checklist_status: Catalog::RequestedItem.checklist_statuses[:no_checklist])
          ri.reload
          expect(ri.checklist_completed?).to be true
        end
      end
    end
  end
end
