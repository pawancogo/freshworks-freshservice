# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Communication::DeleteWsCommunicationsWorker do
  include CommunicationHelper

  it { is_expected.to be_retryable 3 }

  it { is_expected.to be_processed_in :communication_delete }

  describe '#perform' do
    it 'destroys communications and its associations' do
      workspace = @account.workspaces.first
      ticket = workspace.tickets.first
      FactoryBot.create_list(:communication_with_channel, 4, account: account, object_id: ticket.display_id, workspace: workspace)
      allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true)
      prefix = "#{Account.current.id}/#{ticket.workspace_id}/"
      expect_any_instance_of(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).with(prefix, S3_CONFIG[:communications_bucket])
      described_class.new.perform({ workspace_id: workspace.display_id })
      expect(ticket.communications.count).to be_zero
    end
  end
end
