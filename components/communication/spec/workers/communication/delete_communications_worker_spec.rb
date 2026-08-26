# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Communication::DeleteCommunicationsWorker do
  include CommunicationHelper

  it { is_expected.to be_retryable 3 }

  it { is_expected.to be_processed_in :communication_delete }

  describe '#perform' do
    it 'destroys communications and its associations' do
      ticket = @account.tickets.first
      FactoryBot.create_list(:communication_with_channel, 4, account: account, object_id: ticket.display_id)
      allow(CloudAdapter::Storage).to receive(:batch_delete).and_return(true)
      prefix = "#{Account.current.id}/#{ticket.workspace_id}/tickets/#{ticket.display_id}/"
      described_class.new.perform({ object_id: ticket.display_id, object_type: 'tickets', workspace_id: ticket.workspace_id, account_id: Account.current.id })
      expect(ticket.communications.count).to be_zero
    end
  end
end
