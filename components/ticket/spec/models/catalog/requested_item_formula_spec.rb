# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Catalog::RequestedItem, '#enqueue_formula_sync_retry', type: :model do
  include Ticket::RequestedItemsTestHelper
  include Catalog::ItemHelper

  let(:sr_display_id) { create_service_request }
  let(:sr_ticket) { get_ticket(sr_display_id) }
  let(:requested_item) do
    sr_ticket.requested_catalog_items.last.tap do |ri|
      ri.retry_formula_sync_after_commit = true
      ri.formula_sync_retry_after_seconds = 45
    end
  end

  context 'when itsm_sr_new_fields? is disabled' do
    before do
      allow(Account.current).to receive(:itsm_sr_new_fields?).and_return(false)
    end

    it 'returns early without enqueuing the worker' do
      expect(SidekiqWorker).not_to receive(:enqueue_at)
      requested_item.send(:enqueue_formula_sync_retry)
    end
  end

  context 'when itsm_sr_new_fields? is enabled' do
    before do
      allow(Account.current).to receive(:itsm_sr_new_fields?).and_return(true)
      User.reset_current_user
    end

    it 'passes current_user_id as nil when User.current is nil' do
      freeze_time = Time.current
      allow(requested_item).to receive(:formula_sync_retry_delay_at).with(45).and_return(freeze_time + 75.seconds)
      allow(User).to receive(:current).and_return(nil)
      expect(SidekiqWorker).to receive(:enqueue_at).with(
        freeze_time + 75.seconds,
        Catalog::RequestedItemFormulaSyncWorker,
        { requested_item_id: requested_item.id, account_id: requested_item.account_id, current_user_id: nil }
      )
      requested_item.send(:enqueue_formula_sync_retry)
    end

    it 'includes current_user_id in worker args when User.current is present' do
      freeze_time = Time.current
      allow(requested_item).to receive(:formula_sync_retry_delay_at).with(45).and_return(freeze_time + 75.seconds)
      user = Account.current.users.first
      user.make_current
      expect(SidekiqWorker).to receive(:enqueue_at).with(
        freeze_time + 75.seconds,
        Catalog::RequestedItemFormulaSyncWorker,
        { requested_item_id: requested_item.id, account_id: requested_item.account_id, current_user_id: user.id }
      )
      requested_item.send(:enqueue_formula_sync_retry)
    ensure
      User.reset_current_user
    end

    it 'resets retry_formula_sync_after_commit to false' do
      allow(requested_item).to receive(:formula_sync_retry_delay_at).and_return(1.minute.from_now)
      allow(SidekiqWorker).to receive(:enqueue_at)
      requested_item.send(:enqueue_formula_sync_retry)
      expect(requested_item.retry_formula_sync_after_commit).to be false
    end

    it 'resets formula_sync_retry_after_seconds to nil' do
      allow(requested_item).to receive(:formula_sync_retry_delay_at).and_return(1.minute.from_now)
      allow(SidekiqWorker).to receive(:enqueue_at)
      requested_item.send(:enqueue_formula_sync_retry)
      expect(requested_item.formula_sync_retry_after_seconds).to be_nil
    end
  end
end
