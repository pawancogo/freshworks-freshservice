# frozen_string_literal: true

require_relative '../../../spec_helper'

module Ticket
  module PostIncidentReport
    RSpec.describe UpdateService do
      include ::Ticket::TicketsTestHelper
      include Ticket::PostIncidentReportHelper

      before do
        allow(CloudAdapter::Storage).to receive(:store)
        allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Updated content</p>' }.to_json)
      end

      let(:ticket) { create_ticket }
      let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id) }
      let(:params) { { subject: 'Updated Subject', content_html: '<p>Updated content</p>' } }

      subject { described_class.new(post_incident_report, params) }

      describe '#call' do
        context 'when item can be updated successfully' do
          it 'assigns attributes and saves the item' do
            expect(post_incident_report).to receive(:assign_attributes).with(params)
            expect(subject).to receive(:parse_template).with(ticket).and_return('<p>Updated content</p>')
            expect(post_incident_report).to receive(:save).and_return(true)

            response = subject.call

            expect(response.success?).to eq(true)
            expect(response.item).to eq(post_incident_report)
            expect(response.error_options_present).to eq(false)
          end
        end
      end

      describe '#parse_template' do
        context 'when content_html is present' do
          it 'calls TemplateParser to parse content_html' do
            expect(TemplateParser).to receive(:call).with(ticket, params[:content_html]).and_call_original
            expect_any_instance_of(TemplateParser).to receive(:call).and_return('<p>Updated content</p>')

            parsed_content = subject.send(:parse_template, ticket)
            expect(parsed_content).to eq('<p>Updated content</p>')
          end
        end

        context 'when content HTML is not present' do
          it 'does not parse the template' do
            params[:content_html] = nil
            expect(subject).not_to receive(:parse_template)
            subject.call
          end
        end
      end

      describe '#build_response' do
        it 'builds a response object with given parameters' do
          response = subject.send(:build_response, success_status: true, item: post_incident_report, error_options_present: false)
          expect(response.success?).to eq(true)
          expect(response.item).to eq(post_incident_report)
          expect(response.error_options_present).to eq(false)
        end
      end
    end
  end
end
