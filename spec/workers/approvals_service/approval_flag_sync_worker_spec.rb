# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ApprovalsService::ApprovalFlagSyncWorker do
  let(:worker) { described_class.new }

  describe '#perform' do
    it 'calls ErmSyncService.call' do
      expect(ApprovalsService::ErmSyncService).to receive(:call)
      worker.perform({})
    end
  end
end
