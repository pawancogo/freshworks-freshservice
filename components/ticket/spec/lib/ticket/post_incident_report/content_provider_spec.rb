# frozen_string_literal: true

require 'rails_helper'
RSpec.describe Ticket::PostIncidentReport::ContentProvider do
  include TicketHelper
  include ::Ticket::TicketsTestHelper

  let(:view) do
    ActionView::Base.with_empty_template_cache.new(ActionView::LookupContext.new(Rails.root.join('app/views')), {}, nil)
  end
  let(:export_utils) { Object.new.extend(described_class) } # Create an object extended with the module

  let(:ticket) do
    Current::MajorIncident.mim_event!
    create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
  end

  let(:associated_ticket) do
    Current::MajorIncident.mim_event!
    create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
  end

  let(:post_incident_report) do
    FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
  end

  before do
    unless @account.features.major_incident?
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        @account.features.major_incident.create
      end
    end
    allow(CloudAdapter::Storage).to receive(:store)
    allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
    allow(CloudAdapter::Storage).to receive(:delete)
  end

  describe '#fetch_pir_content' do
    it 'renders HTML content for PIR with timeline' do
      html_content = export_utils.send(:fetch_pir_content, post_incident_report.display_id)
      expect(html_content).to include('<!DOCTYPE html')
      expect(html_content).to include('post-incident-report-container')
    end

    it 'renders HTML content with unicode characters without error' do
      allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World, with unicode ‘, ’, “, ”    …</p>' }.to_json)
      expect do
        export_utils.send(:fetch_pir_content, post_incident_report.display_id)
      end.not_to raise_error
    end

    it 'renders HTML content for PIR with timeline as table' do
      content_html = export_utils.send(:fetch_pir_content, post_incident_report.display_id, timeline_as_table: true)
      table_style_present = content_html.include?('table style=')
      specific_rows_present = content_html.include?('Promoted as major incident') &&
                              content_html.include?('Ackonwledged by agent') &&
                              content_html.include?('Incident Resolution') &&
                              content_html.include?('Incident Creation')
      table_style_present && specific_rows_present
    end

    it 'renders HTML content for PIR with UTF-8 charset in meta' do
      content_html = export_utils.send(:fetch_pir_content, post_incident_report.display_id)
      expect(content_html).to include('<meta charset="UTF-8">')
    end

    describe '#fetch_content_with_timeline_as_table' do
      it 'renders content with timeline as table when targeted elements are present' do
        # Create an example HTML content with targeted elements
        example_html = <<-HTML
          <div>
            <div id="incident-overview-timeline"></div>
            <strong id="incident-overview-title">This is the title</strong>
            <div id="incident-overview-1">Timeline 1</div>
            <div id="incident-overview-2">Timeline 2</div>
          </div>
        HTML

        allow(@pir).to receive(:content_html).and_return(example_html)
        content_with_table = export_utils.send(:fetch_content_with_timeline_as_table)
        expect(content_with_table).to_not include('incident-overview-timeline')
        expect(content_with_table).to include('incident-creation')
        expect(content_with_table).to include('promoted-major-incident')
        expect(content_with_table).to include('acknowledged-by-agent')
        expect(content_with_table).to include('incident-resolution')
      end

      it 'returns original content when not all targeted elements are present' do
        example_html = <<-HTML
          <div>
            <div id="incident-overview-timeline"></div>
            <div id="incident-overview-1">Timeline 1</div>
            <div id="incident-overview-2">Timeline 2</div>
          </div>
        HTML

        allow(@pir).to receive(:content_html).and_return(example_html)
        content_with_table = export_utils.send(:fetch_content_with_timeline_as_table)
        expect(content_with_table).to include('Timeline 1')
      end

      it 'returns original content when targeted elements are not present' do
        example_html = '<div>No targeted elements</div>'

        allow(@pir).to receive(:content_html).and_return(example_html)
        original_content = export_utils.send(:fetch_content_with_timeline_as_table)
        expect(original_content).to include('No targeted elements')
      end
    end
  end

  describe '#related_incidents' do
    it 'returns the correct related incidents for orphan ticket ' do
      export_utils.instance_variable_set(:@mi_ticket, ticket)
      related_incidents = export_utils.send(:related_incidents)
      expect(related_incidents).to be_empty
    end

    it 'returns an array with related incidents for a major ticket' do
      child_ticket = create_related_ticket({})
      export_utils.instance_variable_set(:@mi_ticket, child_ticket.major_ticket)
      related_incidents = export_utils.send(:related_incidents)
      expect(related_incidents).not_to be_empty
      expect(related_incidents.count).to eq(1)
      expect(related_incidents).to include(child_ticket)
    end

    it 'returns an array with the promoted major incident for a minor ticket' do
      child_ticket = create_related_ticket({})
      export_utils.instance_variable_set(:@mi_ticket, child_ticket)
      related_incidents = export_utils.send(:related_incidents)
      expect(related_incidents).to eq([child_ticket.major_ticket])
    end
  end
end
