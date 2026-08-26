# frozen_string_literal: true

require 'spec_helper'
require_relative '../../document_generator_helper.rb'

RSpec.describe DocumentGenerator::PdfGenerator, type: :worker do
  include DocumentGeneratorHelper

  before do
    Account.fetch_by_id(@account.id).make_current
    @primary_workspace = Workspace.primary_workspace
    @template = build_doc_template(name: 'Template 2', esign_app_id: 10151, workspace_id: @primary_workspace.id, attachment: true)
  end

  it 'when fcs flag is enabled' do
    allow_any_instance_of(Account).to receive(:esm_fcs?).and_return(true)
    allow_any_instance_of(FileConverter::Service).to receive(:call).and_return({ success: true, data: { file_size: 12345 } })
    allow(subject).to receive(:requested_item).and_return(@requested_item)
    subject.perform(attachment_id: @template.attachment.id, workspace_id: @primary_workspace.display_id, template_id: @template.id)
    expect(@template.reload.pdf_attachment).to be_present
  end

  it 'when fcs flag is enabled and failed' do
    allow_any_instance_of(Account).to receive(:esm_fcs?).and_return(true)
    allow(DocumentGenerator::Converters::DocxToPdfAttachment).to receive(:call).and_return({ success: false, error: 'Conversion failed', error_code: 'conversion_failed' })
    allow(subject).to receive(:requested_item).and_return(@requested_item)
    expect do
      subject.perform(attachment_id: @template.attachment.id, workspace_id: @primary_workspace.display_id, template_id: @template.id)
    end.to raise_error(Result::Error) { |error| expect(error.code).to eq(:fcs_conversion_failure) }
  end
end
