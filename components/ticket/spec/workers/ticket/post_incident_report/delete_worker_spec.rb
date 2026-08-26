# frozen_string_literal: true

require_relative '../../../spec_helper'

module Ticket
  module PostIncidentReport
    RSpec.describe DeleteWorker, type: :worker do
      include ::Ticket::TicketsTestHelper
      include ::Ticket::PostIncidentReportHelper

      it { is_expected.to be_retryable 3 }

      it { is_expected.to be_processed_in :pir_delete }

      describe '#perform' do
        before do
          unless @account.features.major_incident?
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
          end
          allow(CloudAdapter::Storage).to receive(:store)
          allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
        end

        let!(:ticket) do
          Current::MajorIncident.mim_event!
          create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        end

        let!(:post_incident_report) do
          FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
        end

        context 'when PIR exists for the given ticket_id' do
          before { allow(CloudAdapter::Storage).to receive(:delete) }

          it 'deletes the associated post-incident report' do
            expect do
              described_class.new.perform(ticket_id: ticket.id)
            end.to change(Helpdesk::PostIncidentReport, :count).by(-1)

            expect { post_incident_report.reload }.to raise_error(ActiveRecord::RecordNotFound)
          end
        end

        context 'when PIR does not exists for the given ticket_id' do
          it 'does nothing' do
            expect do
              described_class.new.perform(ticket_id: -1)
            end.not_to change(Helpdesk::PostIncidentReport, :count)
          end
        end
      end
    end
  end
end
