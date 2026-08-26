# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Ticket::PostIncidentReport::UpdateWorker do

  include TicketHelper
  include Ticket::PostIncidentReportHelper

  before(:each) do
    unless @account.features.major_incident?
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        @account.features.major_incident.create
      end
    end
    allow(CloudAdapter::Storage).to receive(:store)
  end

  let(:ticket) do
    Current::MajorIncident.mim_event!
    create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
  end

  let(:template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active) }

  let!(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id, post_incident_report_template_id: template.id) }

  it { is_expected.to be_retryable 1 }

  it { is_expected.to be_processed_in :update_dependent_entities }

  describe '#perform' do

    it 'should return if workspace_id is nil' do
      args = { current_user_id: @agent.id, template_id: template.id, workspace_id: Faker::Number.number(digits: 8).to_i, params: { post_incident_report_template_id: nil } }
      expect(Ticket::PostIncidentReport::UpdateService).not_to receive(:call)
      described_class.new.perform(args)
      expect(post_incident_report.reload.post_incident_report_template_id).not_to be_nil
    end

    it 'should receive call and update' do
      args = { current_user_id: @agent.id, template_id: template.id, workspace_id: Workspace.primary_workspace_display_id, params: { post_incident_report_template_id: nil } }
      allow(Ticket::PostIncidentReport::UpdateService).to receive(:call).and_call_original
      described_class.new.perform(args)
      expect(Ticket::PostIncidentReport::UpdateService).to have_received(:call)
      expect(post_incident_report.reload.post_incident_report_template_id).to be_nil
    end
  end
end
