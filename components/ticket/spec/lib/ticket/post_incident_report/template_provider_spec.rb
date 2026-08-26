# frozen_string_literal: true

require 'rails_helper'
RSpec.describe Ticket::PostIncidentReport::TemplateProvider do
  let(:view) do
    ActionView::Base.with_empty_template_cache.new(ActionView::LookupContext.new(Rails.root.join('app/views')), {}, nil)
  end
  let(:export_utils) { Object.new.extend(described_class) } # Create an object extended with the module

  let(:template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active) }

  before do
    Helpdesk::PostIncidentReportTemplate.where(account_id: @account.id).delete_all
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

  describe '#fetch_pir_template_content' do
    it 'renders HTML content for PIR Template with timeline' do
      html_content = export_utils.send(:fetch_pir_template_content, template.id)
      expect(html_content).to include('Incident details')
      expect(html_content).to include('post-incident-report-container')
    end

    it 'renders HTML content with unicode characters without error' do
      allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World, with unicode ‘, ’, “, ”    …</p>' }.to_json)
      expect do
        export_utils.send(:fetch_pir_template_content, template.id)
      end.not_to raise_error
    end

    it 'renders HTML content for default PIR Template with timeline as table' do
      content_html = export_utils.send(:fetch_pir_template_content, template.id, timeline_as_table: true)
      table_style_present = content_html.include?('table style=')
      specific_rows_present = content_html.include?('Promoted as major incident') &&
                              content_html.include?('Ackonwledged by agent') &&
                              content_html.include?('Incident Resolution') &&
                              content_html.include?('Incident Creation')
      table_style_present && specific_rows_present
    end

    it 'renders HTML content for PIR Template' do
      content_html = export_utils.send(:fetch_pir_template_content, template.id)
      expect(content_html).to include('<style type="text/css">')
    end

    it 'renders content with timeline as table when targeted elements are present' do
      pir_template = FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active, name: Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME)
      content_with_table = export_utils.send(:fetch_pir_template_content, pir_template.id, timeline_as_table: true)
      expect(content_with_table).to include('<div><strong>Incident details</strong></div>')
    end

    context '#fetch_content_with_timeline_as_table' do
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

        allow(@pir_template).to receive(:template_data).and_return(example_html)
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

        allow(@pir_template).to receive(:template_data).and_return(example_html)
        content_with_table = export_utils.send(:fetch_content_with_timeline_as_table)
        expect(content_with_table).to include('Timeline 1')
      end

      it 'returns original content when targeted elements are not present' do
        example_html = '<div>No targeted elements</div>'

        allow(@pir_template).to receive(:template_data).and_return(example_html)
        original_content = export_utils.send(:fetch_content_with_timeline_as_table)
        expect(original_content).to include('No targeted elements')
      end

      it 'rescues the error and logs a message while returning the original content' do
        example_html = <<-HTML
          <div>
            <div id="incident-overview-timeline"></div>
            <div id="incident-overview-1">Timeline 1</div>
            <div id="incident-overview-2">Timeline 2</div>
          </div>
        HTML

        allow(@pir_template).to receive(:template_data).and_return(example_html)
        allow_any_instance_of(Nokogiri::HTML4::Document).to receive(:xpath).and_raise(ArgumentError)
        expect(Rails.logger).to receive(:error).with(/Error while fetching pir_template content/)
        result = export_utils.send(:fetch_content_with_timeline_as_table)
        expect(result).to eq(@pir_template.template_data.to_s)
      end
    end
  end

  describe '#extract_time' do
    it 'extracts the second child div text from the given selector' do
      html_content = Nokogiri::HTML('<div id="incident-creation"><div>Title</div><div>2024-12-01 10:00:00</div></div>')
      time = export_utils.send(:extract_time, html_content, '#incident-creation')
      expect(time).to eq('2024-12-01 10:00:00')
    end

    it 'returns an empty string if time element is not found' do
      html_content = Nokogiri::HTML('<div id="incident-creation"></div>')
      time = export_utils.send(:extract_time, html_content, '#incident-creation')
      expect(time).to eq('')
    end
  end

  describe '#extract_title' do
    it 'extracts the first child div text from the given selector' do
      html_content = Nokogiri::HTML('<div id="incident-creation"><div>Incident Title</div><div>2024-12-01 10:00:00</div></div>')
      title = export_utils.send(:extract_title, html_content, '#incident-creation')
      expect(title).to eq('Incident Title')
    end

    it 'returns an empty string if title element is not found' do
      html_content = Nokogiri::HTML('<div id="incident-creation"><div></div></div>')
      title = export_utils.send(:extract_title, html_content, '#incident-creation')
      expect(title).to eq('')
    end
  end
end
