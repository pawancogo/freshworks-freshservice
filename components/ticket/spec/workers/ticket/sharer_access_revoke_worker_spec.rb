# frozen_string_literal: true

RSpec.describe Ticket::SharerAccessRevokeWorker, type: :worker, account_mode: :msp do

  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :ticket_bulk_actions }
    it { is_expected.to be_retryable 0 }
  end

  describe '#perform' do
    let(:ticket_id) { Faker::Number.number.to_i }

    it 'calls the SharerAccessRevokeService' do
      expect(Ticket::SharerAccessRevokeService).to receive(:call).with(ticket_id: ticket_id)
      subject.perform(ticket_id: ticket_id)
    end
  end
end
