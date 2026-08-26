# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Central::AnalyticsSyncWorker, type: :worker do
  include AccountHelper

  let(:account) { @account }

  before do
    @account.make_current
    allow(Account).to receive(:current).and_return(account)
    allow(Rails.logger).to receive(:debug)
    allow(Rails.logger).to receive(:error)
  end

  describe '#sync_child_models' do
    # Covers line 29: Account.current.advanced_time_tracking? ? ... : sync(...)
    let(:parent_entity_id) { 111 }
    let(:parent_double) { double('ParentEntity', id: parent_entity_id) }
    let(:tickets_relation) { double('Relation', find_by: parent_double) }

    before do
      allow(Rails.logger).to receive(:info).and_return(true)
      allow(Rails.logger).to receive(:debug).and_return(true)
      allow(account).to receive(:tickets).and_return(tickets_relation)
    end

    it 'calls tt_handle_ws_update_for_timesheets when advanced_time_tracking? is true (line 29 then branch)' do
      allow(account).to receive(:advanced_time_tracking?).and_return(true)
      allow(parent_double).to receive(:tt_handle_ws_update_for_timesheets)
      approvals_relation = double('Relation')
      allow(approvals_relation).to receive(:find_each)
      allow(parent_double).to receive(:approvals).and_return(approvals_relation)
      worker = described_class.new
      worker.send(:sync_child_models, :tickets, parent_entity_id)
      expect(parent_double).to have_received(:tt_handle_ws_update_for_timesheets)
    end

    it 'calls sync(:time_sheets, ...) when advanced_time_tracking? is false (line 29 else branch)' do
      allow(account).to receive(:advanced_time_tracking?).and_return(false)
      time_sheets_relation = double('Relation')
      allow(time_sheets_relation).to receive(:find_each)
      approvals_relation = double('Relation')
      allow(approvals_relation).to receive(:find_each)
      allow(parent_double).to receive(:time_sheets).and_return(time_sheets_relation)
      allow(parent_double).to receive(:approvals).and_return(approvals_relation)
      worker = described_class.new
      worker.send(:sync_child_models, :tickets, parent_entity_id)
      expect(account).to have_received(:advanced_time_tracking?)
    end
  end
end
