# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../document_generator_helper.rb'

RSpec.describe DocumentGenerator::Ticket::ESignatureAutoGenerationWorker, type: :worker do
  include DocumentGeneratorHelper

  before do
    primary_workspace = Workspace.primary_workspace
    @template = build_doc_template(name: 'Template 2', esign_app_id: 10151, workspace_id: primary_workspace.id, attachment: true)
    @catalog_item = build_catalog_item(workspace_id: primary_workspace.display_id, template_id: @template.id)
    @requested_item = build_requested_item(workspace_id: primary_workspace.display_id, catalog_item_id: @catalog_item.id)
    # Stub the attachment host used by the e-signature worker tests.
    stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
  end

  it 'esign app is enabled'  do
    allow(subject).to receive(:requested_item).and_return(@requested_item)
    allow(subject).to receive(:service_request).and_return(@requested_item.service_request)
    allow(subject).to receive(:generate_document)
    allow_any_instance_of(DocumentTemplate).to receive(:resolved_esign_app_id).and_return(DocTemplate::Constants::NATIVE_APP_ID)
    subject.handle_document_generation
  end

  it 'esign app is disabled' do
    allow(subject).to receive(:requested_item).and_return(@requested_item)
    allow(subject).to receive(:service_request).and_return(@requested_item.service_request)
    allow(subject).to receive(:check_esign_app_enabled).and_return(false)
    expect(BaseRedis).to receive(:remove_key)
    subject.handle_document_generation
  end

  it 'returns false and calls signature_request_failed when signature_request is invalid for non-email reasons' do
    allow(subject).to receive(:esign_request_payload).and_return({ meta_data: {} })
    mock_validation = instance_double('ESignature::RequestArgsValidation', valid?: false, errors: { signature_meta: ['Some other error'] }, error_options: { foo: 'bar' })
    allow(ESignature::RequestArgsValidation).to receive(:new).and_return(mock_validation)
    allow(subject).to receive(:requested_item).and_return(@requested_item)
    allow(Account).to receive_message_chain(:current, :id).and_return(1)
    allow(subject).to receive(:service_request).and_return(double(display_id: 'TICKET-1'))
    allow(subject).to receive(:signature_request_failed)
    expect(subject).to receive(:signature_request_failed)
    expect(Rails.logger).to receive(:tagged).with('SIGNATURE-REQUESTER-AUTO-VALIDATION-FAILED').and_yield
    expect(Rails.logger).to receive(:error).with(
      /account_id:1 requested_item_id:#{@requested_item.id} ticket_id:TICKET-1 Error: \n {foo: \"bar\"}/
    )
    expect(subject.send(:valid_signature_args?)).to eq(false)
  end

  it 'sets ESIGN_EMAIL_VALIDATION_FAILED for empty strings in signature_meta' do
    meta_data = {
      email_meta: {
        title: 'Document for you to sign',
        subject: 'Document for you to sign',
        message: 'Hi, You have been requested by Support:Apple MacBook to sign this document. Please complete this at your earliest convenience. Thank you.'
      },
      signature_meta: [ { name: '', email_address: '', order: 0 } ]
    }
    allow(subject).to receive(:esign_request_payload).and_return({ meta_data: meta_data })
    allow(subject).to receive(:requested_item).and_return(@requested_item)
    allow(Account).to receive_message_chain(:current, :id).and_return(1)
    allow(subject).to receive(:service_request).and_return(double(display_id: 'TICKET-1'))
    key = Redis::RedisKeys.multi_key(:e_signature_status, 1, @requested_item.id)
    expect(BaseRedis).to receive(:set_key_and_expiry).with(key, {status: ::DocumentGenerator::Constants::ESIGN_EMAIL_VALIDATION_FAILED}.to_json)
    expect(subject.send(:valid_signature_args?)).to eq(false)
  end

  it 'sets ESIGN_EMAIL_VALIDATION_FAILED for nulls in signature_meta' do
    meta_data = {
      email_meta: {
        title: 'Document for you to sign',
        subject: 'Document for you to sign',
        message: 'Hi, You have been requested by Support:Apple MacBook to sign this document. Please complete this at your earliest convenience. Thank you.'
      },
      signature_meta: [ { name: nil, email_address: nil, order: 0 } ]
    }
    allow(subject).to receive(:esign_request_payload).and_return({ meta_data: meta_data })
    allow(subject).to receive(:requested_item).and_return(@requested_item)
    allow(Account).to receive_message_chain(:current, :id).and_return(1)
    allow(subject).to receive(:service_request).and_return(double(display_id: 'TICKET-1'))
    key = Redis::RedisKeys.multi_key(:e_signature_status, 1, @requested_item.id)
    expect(BaseRedis).to receive(:set_key_and_expiry).with(key, {status: ::DocumentGenerator::Constants::ESIGN_EMAIL_VALIDATION_FAILED}.to_json)
    expect(subject.send(:valid_signature_args?)).to eq(false)
  end

  it 'calls signature_request_failed and returns false for non-email signature validation errors' do
    allow(subject).to receive(:esign_request_payload).and_return({ meta_data: {} })
    mock_validation = instance_double('ESignature::RequestArgsValidation', valid?: false, errors: { signature_meta: ['random error'] }, error_options: { foo: 'bar' })
    allow(ESignature::RequestArgsValidation).to receive(:new).and_return(mock_validation)
    allow(subject).to receive(:requested_item).and_return(@requested_item)
    allow(Account).to receive_message_chain(:current, :id).and_return(1)
    allow(subject).to receive(:service_request).and_return(double(display_id: 'TICKET-1'))
    expect(subject).to receive(:signature_request_failed)
    expect(subject.send(:valid_signature_args?)).to eq(false)
  end

  it 'removes duplicate signature_meta entries by email_address' do
    meta_data = {
      email_meta: {
        title: 'Document for you to sign',
        subject: 'Document for you to sign',
        message: 'Please sign this document.'
      },
      signature_meta: [
        { name: 'Hasan', email_address: 'hasbi1773@yopmail.com', order: 0, label: 'Signee' },
        { name: 'Hasan', email_address: 'hasbi1773@yopmail.com', order: 0, label: 'Signee' },
        { name: 'Hasan', email_address: 'hasbi1773@yopmail.com', order: 0, label: 'Signee' }
      ]
    }
    esign_args = { attachment_id: 1, template_id: 1, requested_item_id: 1, meta_data: meta_data }
    allow(subject).to receive(:esign_req_args).and_return(esign_args)

    subject.send(:deduplicate_signature_meta)

    expect(esign_args[:meta_data][:signature_meta].size).to eq(1)
    expect(esign_args[:meta_data][:signature_meta].first[:email_address]).to eq('hasbi1773@yopmail.com')
  end

  it 'does not modify esign_req_args when signature_meta is not an array' do
    esign_args = { attachment_id: 1, template_id: 1, requested_item_id: 1, meta_data: { email_meta: {} } }
    allow(subject).to receive(:esign_req_args).and_return(esign_args)

    expect { subject.send(:deduplicate_signature_meta) }.not_to raise_error
    expect(esign_args[:meta_data][:signature_meta]).to be_nil
  end

  context 'ESignature::SignatureService NotImplementedError'  do
    let(:meta_data) { { signature_meta: [{ name: 'John Doe', email: 'john@example.com' }], email_id: 'john@example.com' } }
    let(:args) do
      {
        attachment_id: @template.attachment.id,
        template_id: @template.id,
        requested_item_id: @requested_item.id,
        meta_data: meta_data
      }
    end

    subject { ESignature::SignatureService.new(args) }

    it 'send_signature_request raises NotImplementedError' do
      expect { subject.send_signature_request }.to raise_error(NotImplementedError)
    end

    it 'send_reminder_request raises NotImplementedError' do
      expect { subject.send_reminder_request }.to raise_error(NotImplementedError)
    end

    it 'cancel_signature_request raises NotImplementedError' do
      expect { subject.cancel_signature_request }.to raise_error(NotImplementedError)
    end

    it 'destroy_signature_request raises NotImplementedError' do
      expect { subject.destroy_signature_request }.to raise_error(NotImplementedError)
    end

    it 'download_file_request raises NotImplementedError' do
      expect { subject.download_file_request }.to raise_error(NotImplementedError)
    end
  end
end
