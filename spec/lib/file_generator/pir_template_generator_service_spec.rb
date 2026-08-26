# frozen_string_literal: true

require 'rails_helper'
RSpec.describe FileGenerator::PirTemplateGeneratorService do

  let(:template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active) }
  let(:args) { { entity_id: template.id} }
  let(:template_generator) { described_class.new(args) }

  before do
    Helpdesk::PostIncidentReportTemplate.where(account_id: @account.id).delete_all
    allow(CloudAdapter::Storage).to receive(:store)
  end

  describe '#fetch_content' do
    it 'fetches PIR Template content' do
      pir_template = FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active, name: Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME)
      template_generator.instance_variable_set(:@pir_template, pir_template)
      content = template_generator.send(:fetch_content)
      expect(content).to include('Incident details')
    end
  end

  describe '#input_s3_file_path' do
    it 'returns the input S3 file path' do
      template_generator.instance_variable_set(:@pir_template, template)
      input_s3_file_path = template_generator.send(:input_s3_file_path)
      expect(input_s3_file_path).to eq("#{template_generator.send(:pir_template_path)}input.html")
    end
  end

  describe '#output_s3_file_path' do
    it 'returns the output S3 file path' do
      template_generator.instance_variable_set(:@pir_template, template)
      output_s3_file_path = template_generator.send(:output_s3_file_path)

      expect(output_s3_file_path).to eq("#{template_generator.send(:pir_template_path)}output.docx")
    end
  end

  describe '#pir_template_path' do
    it 'returns the expected pir path' do
      template_generator.instance_variable_set(:@pir_template, template)
      pir_template_path = template_generator.send(:pir_template_path)

      expect(pir_template_path).to eq(Ticket::PostIncidentReport::Constants.pir_template_export_path(
        account_id: @account.id, template_id: template.id, workspace_id: template.workspace_id
      ))
    end
  end

  describe '#s3_bucket_name' do
    it 'returns the S3 bucket name' do
      s3_bucket_name = template_generator.send(:s3_bucket_name)

      expect(s3_bucket_name).to eq(S3_CONFIG[:bucket])
    end
  end

  describe '#convert_to_format' do
    it 'returns the expected conversion format' do
      convert_to_format = template_generator.send(:convert_to_format)

      expect(convert_to_format).to eq('docx')
    end
  end

  describe '#convert_from_format' do
    it 'returns the expected conversion format' do
      convert_from_format = template_generator.send(:convert_from_format)

      expect(convert_from_format).to eq('html')
    end
  end

  describe '#call' do
    it 'calls generate_content' do
      expect(template_generator).to receive(:generate_content)

      template_generator.call
    end
  end
end
