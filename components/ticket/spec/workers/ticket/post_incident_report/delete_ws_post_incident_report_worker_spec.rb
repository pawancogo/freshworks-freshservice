# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Ticket::PostIncidentReport::DeleteWsWorker do

  include TicketHelper
  it { is_expected.to be_retryable 3 }

  it { is_expected.to be_processed_in :pir_delete }

  describe '#perform' do
    it 'destroys post incident reports and its associations' do
      allow(CloudAdapter::Storage).to receive(:store)
      workspace = @account.workspaces.first
      ticket = create_ticket(workspace_id: workspace.id)
      FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace: workspace)
      allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true)
      prefix = "#{Digest::SHA256.hexdigest(Account.current.id.to_s)}/#{ticket.workspace_id}/"
      expect_any_instance_of(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).with(prefix, S3_CONFIG[:post_incident_reports_bucket])
      described_class.new.perform({ workspace_id: workspace.display_id })
      expect(ticket.post_incident_report).to be_nil
    end
  end
end
