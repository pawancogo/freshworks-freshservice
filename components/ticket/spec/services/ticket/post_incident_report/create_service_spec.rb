# frozen_string_literal: true

require_relative '../../../spec_helper'

module Ticket
  module PostIncidentReport
    RSpec.describe CreateService do
      include ::Ticket::TicketsTestHelper
      include PostIncidentReportHelper

      let(:ticket) { create_ticket }
      let(:params) do
        post_incident_report_params(ticket.display_id)
      end

      before do
        allow(subject).to receive(:current_user).and_return(@agent)
        allow(CloudAdapter::Storage).to receive(:store)
      end

      subject { described_class.new(ticket, params) }

      describe '#call' do
        let(:post_incident_report) { FactoryBot.build(:post_incident_report, ticket_id: ticket.display_id) }

        it 'builds a successful response when save is successful' do
          response = subject.call
          expect(response.success?).to be true
        end

        it 'sets the updated_by attribute' do
          report = subject.call
          expect(report.item.updated_by).to eq(@agent.id)
        end

        it 'sets the workspace_id attribute' do
          report = subject.call
          expect(report.item.workspace_id).to eq(ticket.workspace_id)
        end

        context 'when content HTML is present' do
          let(:parsed_template) { '<p>Parsed content.</p>' }

          before do
            allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': parsed_template }.to_json)
          end

          it 'parses the template' do
            expect(subject).to receive(:parse_template).with(ticket)
            subject.call
          end

          it 'assigns the parsed HTML content to content_html' do
            allow(subject).to receive(:parse_template).with(ticket).and_return(parsed_template)
            report = subject.call
            expect(report.item.content_html).to eq(parsed_template)
          end
        end
      end
    end
  end
end
