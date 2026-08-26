# frozen_string_literal: true

require 'rails_helper'
RSpec.describe FileGenerator::PirContentGeneratorService do
  include ::Ticket::TicketsTestHelper

  let(:ticket) do
    Current::MajorIncident.mim_event!
    create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
  end

  let(:post_incident_report) do
    FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
  end

  let(:args) { { entity_id: post_incident_report.display_id } }
  let(:content_generator) { described_class.new(args) }

  before do
    allow(CloudAdapter::Storage).to receive(:store)
  end

  describe '#fetch_content' do
    it 'fetches PIR content' do
      allow_any_instance_of(Ticket::PostIncidentReport::ContentProvider).to receive(:fetch_pir_content).with(post_incident_report.display_id, { timeline_as_table: true }).and_return('<div> Incident overview </div>')
      content_generator.instance_variable_set(:@pir, post_incident_report)
      content = content_generator.send(:fetch_content)
      expect(content).to include('Incident overview')
    end
  end

  describe '#input_s3_file_path' do
    it 'returns the input S3 file path' do
      content_generator.instance_variable_set(:@pir, post_incident_report)
      input_s3_file_path = content_generator.send(:input_s3_file_path)
      expect(input_s3_file_path).to eq("#{content_generator.send(:pir_path)}input.html")
    end
  end

  describe '#output_s3_file_path' do
    it 'returns the output S3 file path' do
      content_generator.instance_variable_set(:@pir, post_incident_report)
      output_s3_file_path = content_generator.send(:output_s3_file_path)

      expect(output_s3_file_path).to eq("#{content_generator.send(:pir_path)}output.docx")
    end
  end

  describe '#pir_path' do
    it 'returns the expected pir path' do
      content_generator.instance_variable_set(:@pir, post_incident_report)
      pir_path = content_generator.send(:pir_path)

      expect(pir_path).to eq(Ticket::PostIncidentReport::Constants.pir_export_path(
        account_id: @account.id, workspace_id: post_incident_report.workspace_id, ticket_id: post_incident_report.ticket.id, id: post_incident_report.id
      ))
    end
  end

  describe '#s3_bucket_name' do
    it 'returns the S3 bucket name' do
      s3_bucket_name = content_generator.send(:s3_bucket_name)

      expect(s3_bucket_name).to eq(S3_CONFIG[:bucket])
    end
  end

  describe '#convert_to_format' do
    it 'returns the expected conversion format' do
      convert_to_format = content_generator.send(:convert_to_format)

      expect(convert_to_format).to eq('docx')
    end
  end

  describe '#convert_from_format' do
    it 'returns the expected conversion format' do
      convert_from_format = content_generator.send(:convert_from_format)

      expect(convert_from_format).to eq('html')
    end
  end

  # Add this test to your PirContentGeneratorService spec
  describe '#call' do
    it 'calls generate_content' do
      expect(content_generator).to receive(:generate_content)

      content_generator.call
    end
  end

  describe '#fetch_content with incidents' do
    it 'fetches PIR content with related incidents' do
      allow(content_generator).to receive(:@mi_ticket).and_return(double('Ticket', orphan_ticket?: false, major_ticket: nil, major_archived_ticket: nil, minor_ticket?: false))
      allow(CloudAdapter::Storage).to receive(:read).and_return('{"msg": "<div>Sample Incident Overview Content</div>"}')
      content_generator.instance_variable_set(:@pir, post_incident_report)
      content = content_generator.send(:fetch_content)
      expect(content).to include('Sample Incident Overview Content')
    end

    it 'fetches PIR content without related incidents' do
      allow(content_generator).to receive(:@mi_ticket).and_return(double('Ticket', orphan_ticket?: false, major_ticket: nil, major_archived_ticket: nil, minor_ticket?: false))
      allow(CloudAdapter::Storage).to receive(:read).and_return('{"msg": "<div>Sample Incident Overview Content</div>"}')
      post_incident_report.update(is_related_incident_enabled: 1)
      content_generator.instance_variable_set(:@pir, post_incident_report)
      content = content_generator.send(:fetch_content)
      expect(content).to include('Sample Incident Overview Content')
    end
  end
end
