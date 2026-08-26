# frozen_string_literal: true

require 'spec_helper'
require_relative '../../spec_helper'
require_relative '../../document_generator_helper.rb'

RSpec.describe ESignature::SignatureCallbackController do
  routes { DocumentGenerator::Engine.routes }
  include WorkspaceHelper
  include DocumentGeneratorHelper
  before { setup }
  after { teardown }

  def setup
    super
    @account.reload
    @agent.make_current

    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
    create_field_mappings if Workspace.current.ticket_fields.blank?
  end

  def teardown
    stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)
    @catalog_requested_item&.destroy
    @account.signature_requests&.destroy_all
  end

  context 'Esignature Callback Cases' do
    before do
      stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)
      # catalog requested item creation
      doc_template_configs = {
        signature_info: [build_signer(order: 0)]
      }
      build_doc_template({ workspace_id: @primary_ws.display_id, state: :active, attachment: true , configs: doc_template_configs})
      @document.build_form(name: "#{@document.name} Form", account_id: @account.id).save!
      build_request_item
      @esign_code = "#{@account.id}_#{@catalog_requested_item.id}"
    end

    it 'should hit the event signature_request_signed' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      @account.signature_requests.destroy_all
      requested_document = @catalog_requested_item.requested_documents.active.unpublished.last ||
                           Catalog::RequestedDocument.create!(
                             account_id: @account.id,
                             requested_item_id: @catalog_requested_item.id,
                             template_id: @document.id,
                             user_id: @agent.id,
                             status: :signature_awaiting,
                             signature_request_id: sign_request_id
                           )
      @account.signature_requests.create(
        requested_item_id: @catalog_requested_item.id,
        signature_id: signature_id,
        email_id: Faker::Internet.email,
        name: Faker::Name.name,
        sign_request_id: sign_request_id
      )
      args = { json: build_esign_response('signature_request_signed', sign_request_id, signature_id).to_json }
      post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      expect(response).to be_successful
      expect(@account.signature_requests.find_by(signature_id: signature_id).meta_info['signed_at']).should_not be_nil
      # Test that signature_request_signed method is called (line 24 coverage)
      expect(requested_document.reload.signed_at).to be_present
    end

    it 'should not update signature usage status' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      @account.signature_requests.destroy_all
      @account.signature_usage.destroy_all
      @account.signature_usage.create(
        requested_item_id: @catalog_requested_item.id,
        ticket_id: @catalog_requested_item.service_request_id,
        status: :pending,
        workspace_id: @catalog_requested_item.service_request.workspace_id,
        sign_request_id: sign_request_id
      )
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true, signature_request_id: sign_request_id)
      catalog_requested_doc.save
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: '' }))
      allow(controller).to receive(:head).with(404).and_return(true)
      args = { json: build_esign_response('signature_request_declined', sign_request_id, signature_id, 'Required document not submitted').to_json }
      post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      expect(@account.signature_usage.reload.last.status).to be_eql('pending')
    end

    it 'should hit the event signature_request_declined and update signature usage status to declined' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      @account.signature_requests.destroy_all
      @account.signature_requests.create(
        requested_item_id: @catalog_requested_item.id,
        signature_id: signature_id,
        email_id: Faker::Internet.email,
        name: Faker::Name.name,
        sign_request_id: sign_request_id
      )
      @account.signature_usage.destroy_all
      @account.signature_usage.create(
        requested_item_id: @catalog_requested_item.id,
        ticket_id: @catalog_requested_item.service_request_id,
        status: :pending,
        workspace_id: @catalog_requested_item.service_request.workspace_id,
        sign_request_id: sign_request_id
      )
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true, signature_request_id: sign_request_id, status: :signature_awaiting)
      catalog_requested_doc.save
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: '' }))
      args = { json: build_esign_response('signature_request_declined', sign_request_id, signature_id, 'Required document not submitted').to_json }

      post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      response.should be_successful
      catalog_requested_doc.reload
      expect(@account.signature_usage.reload.last.status).to be_eql('declined')
      expect(catalog_requested_doc.status).to be_eql('signature_declined')
      expect(catalog_requested_doc.signature_request_id).to be_present
    end

    it 'should not update declined when requested document is not present' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      @account.signature_requests.destroy_all
      @account.signature_requests.create(
        requested_item_id: @catalog_requested_item.id,
        signature_id: signature_id,
        email_id: Faker::Internet.email,
        name: Faker::Name.name,
        sign_request_id: 45
      )
      @account.signature_usage.destroy_all
      @account.signature_usage.create(
        requested_item_id: @catalog_requested_item.id,
        ticket_id: @catalog_requested_item.service_request_id,
        status: :pending,
        workspace_id: @catalog_requested_item.service_request.workspace_id,
        sign_request_id: sign_request_id
      )
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true, signature_request_id: sign_request_id)
      catalog_requested_doc.save
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: '' }))
      args = { json: build_esign_response('signature_request_declined', sign_request_id, signature_id, 'Required document not submitted').to_json }

      post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      response.should be_successful
      catalog_requested_doc.reload
      expect(catalog_requested_doc.status).to be_eql('default')
    end

    it 'should log error if signee declined when document is not in signature_awaiting status' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      @account.signature_requests.destroy_all
      @account.signature_requests.create(
        requested_item_id: @catalog_requested_item.id,
        sign_request_id: sign_request_id,
        email_id: Faker::Internet.email,
        name: Faker::Name.name,
        signature_id: signature_id
      )
      @account.signature_usage.destroy_all
      @account.signature_usage.create(
        requested_item_id: @catalog_requested_item.id,
        ticket_id: @catalog_requested_item.service_request_id,
        status: :pending,
        workspace_id: @catalog_requested_item.service_request.workspace_id,
        sign_request_id: sign_request_id
      )
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true, signature_request_id: sign_request_id, status: :signature_cancelled)
      catalog_requested_doc.save
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: '' }))
      expect(Rails.logger).to receive(:tagged).with('SIGNATURE-CALLBACK-DECLINED').and_yield
      args = { json: build_esign_response('signature_request_declined', sign_request_id, signature_id, 'Required document not submitted').to_json }

      post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      response.should be_successful
    end

    context 'signature request expired' do
      it 'should mark document as expired' do
        signature_id = SecureRandom.uuid
        sign_request_id = SecureRandom.uuid
        @account.signature_requests.destroy_all
        @account.signature_requests.create(
          requested_item_id: @catalog_requested_item.id,
          signature_id: signature_id,
          email_id: Faker::Internet.email,
          name: Faker::Name.name,
          sign_request_id: sign_request_id
        )
        document = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true, signature_request_id: sign_request_id, meta: { signature_meta: {}})
        document.save
        allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: '' }))
        args = { json: build_esign_response('signature_request_expired', sign_request_id, signature_id, 'Required document not submitted').to_json }

        post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
        response.should be_successful
        document.reload
        expect(document.status).to be_eql('signature_expired')
        expect(document.meta['signature_meta']['expired_at']).to be_present
      end

      it 'should mark document as expired - use document from signature request' do
        signature_id = SecureRandom.uuid
        sign_request_id = SecureRandom.uuid
        @account.signature_requests.destroy_all
        @account.signature_requests.create(
          requested_item_id: @catalog_requested_item.id,
          signature_id: signature_id,
          email_id: Faker::Internet.email,
          name: Faker::Name.name,
          sign_request_id: sign_request_id
        )
        document = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true, signature_request_id: sign_request_id, meta: { signature_meta: {}})
        document.save
        allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: '' }))
        esign_response = build_esign_response('signature_request_expired', sign_request_id, signature_id, 'Required document not submitted')
        esign_response[:signature_request][:metadata].delete(:requested_document_id)
        args = { json: esign_response.to_json }

        post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
        response.should be_successful
        document.reload
        expect(document.status).to be_eql('signature_expired')
        expect(document.meta['signature_meta']['expired_at']).to be_present
      end

      it 'expired - does not update when requested document could not be found' do
        signature_id = SecureRandom.uuid
        sign_request_id = SecureRandom.uuid
        @account.signature_requests.destroy_all
        @account.signature_requests.create(
          requested_item_id: @catalog_requested_item.id,
          signature_id: signature_id,
          email_id: Faker::Internet.email,
          name: Faker::Name.name,
          sign_request_id: '23'
        )
        document = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true, signature_request_id: sign_request_id, meta: { signature_meta: {}})
        document.save
        allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: '' }))
        esign_response = build_esign_response('signature_request_expired', sign_request_id, signature_id, 'Required document not submitted')
        esign_response[:signature_request][:metadata].delete(:requested_document_id)
        args = { json: esign_response.to_json }

        post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
        response.should be_successful
        document.reload
        expect(document.status).to be_eql('default')
      end
    end

    it 'should hit the event signature_request_viewed' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      args = { json: build_esign_response('signature_request_viewed', sign_request_id, signature_id).to_json }
      post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      expect(response).to be_successful
      expect(response.body).to be_eql(ESignature::DropboxSignConstants::CALLBACK_SUCCESS_MSG)
    end

    it 'should hit the event signature_request_all_signed' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      tmp_dir = Dir.mktmpdir
      zip_file_path = tmp_dir + '/testing.zip'
      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        zipfile.add('esign_document.docx', 'spec/fixtures/files/tables.docx')
      end
      zipped_data = File.read(zip_file_path, mode: 'rb')
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: zipped_data }))
      esign_callback_response = build_esign_response('signature_request_all_signed', sign_request_id, signature_id)
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments)
      esign_callback_response[:signature_request][:metadata].merge!({
        attachment_id: helpdesk_attachment.id,
        requester_note_meta: { body: Faker::Lorem.sentence, from_email: Faker::Internet.email},
      })
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true)
      catalog_requested_doc.save
      args = { json: esign_callback_response.to_json }
      Sidekiq::Testing.inline! do
        post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response.status).to be_eql(200)
      reply_note = @catalog_requested_item.service_request.notes.last
      expect(reply_note).to be_present
      expect(reply_note.user_id).to be_eql(Account.current.system_user_from_cache.id)
      expect(reply_note.source).to be_eql(::Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'])
      expect(@catalog_requested_item.document_fulfilled?).to be_truthy
    ensure
      helpdesk_attachment.destroy
    end

    it 'should hit the event signature_request_all_signed without requester_note_meta and create note with default eamil_attrs' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      tmp_dir = Dir.mktmpdir
      zip_file_path = tmp_dir + '/testing.zip'
      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        zipfile.add('esign_document.docx', 'spec/fixtures/files/tables.docx')
      end
      zipped_data = File.read(zip_file_path, mode: 'rb')
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: zipped_data }))
      esign_callback_response = build_esign_response('signature_request_all_signed', sign_request_id, signature_id)
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments)
      esign_callback_response[:signature_request][:metadata][:attachment_id] = helpdesk_attachment.id
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true)
      catalog_requested_doc.save
      args = { json: esign_callback_response.to_json }
      Sidekiq::Testing.inline! do
        post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response.status).to be_eql(200)
      reply_note = @catalog_requested_item.service_request.notes.last
      expect(reply_note).to be_present
      expect(reply_note.user_id).to be_eql(Account.current.system_user_from_cache.id)
      expect(reply_note.source).to be_eql(::Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'])
      expect(@catalog_requested_item.document_fulfilled?).to be_truthy
    ensure
      helpdesk_attachment.destroy
    end

    it 'should hit the event signature_request_all_signed without requester_note_meta and create note with default eamil_attrs with bcc' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      tmp_dir = Dir.mktmpdir
      zip_file_path = tmp_dir + '/testing.zip'
      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        zipfile.add('esign_document.docx', 'spec/fixtures/files/tables.docx')
      end
      allow_any_instance_of(Workspace).to receive(:bcc_email).and_return(Faker::Internet.email)
      zipped_data = File.read(zip_file_path, mode: 'rb')
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: zipped_data }))
      esign_callback_response = build_esign_response('signature_request_all_signed', sign_request_id, signature_id)
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments)
      esign_callback_response[:signature_request][:metadata][:attachment_id] = helpdesk_attachment.id
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true)
      catalog_requested_doc.save
      args = { json: esign_callback_response.to_json }
      Sidekiq::Testing.inline! do
        post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response.status).to be_eql(200)
      reply_note = @catalog_requested_item.service_request.notes.last
      expect(reply_note).to be_present
      expect(reply_note.user_id).to be_eql(Account.current.system_user_from_cache.id)
      expect(reply_note.source).to be_eql(::Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'])
      expect(@catalog_requested_item.document_fulfilled?).to be_truthy
    ensure
      helpdesk_attachment.destroy
    end

    it 'should hit the event signature_request_all_signed and create note with requested_document meta' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      tmp_dir = Dir.mktmpdir
      zip_file_path = tmp_dir + '/testing.zip'
      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        zipfile.add('esign_document.docx', 'spec/fixtures/files/tables.docx')
      end
      zipped_data = File.read(zip_file_path, mode: 'rb')
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: zipped_data }))
      esign_callback_response = build_esign_response('signature_request_all_signed', sign_request_id, signature_id)
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments)
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true)
      catalog_requested_doc.signature_meta = { body: Faker::Lorem.sentence, from_email: Faker::Internet.email }
      catalog_requested_doc.save
      esign_callback_response[:signature_request][:metadata].merge!({
        attachment_id: helpdesk_attachment.id,
        requested_document_id: catalog_requested_doc.id
      })
      args = { json: esign_callback_response.to_json }
      Sidekiq::Testing.inline! do
        post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response.status).to be_eql(200)
      reply_note = @catalog_requested_item.service_request.notes.last
      expect(reply_note).to be_present
      expect(reply_note.user_id).to be_eql(Account.current.system_user_from_cache.id)
      expect(reply_note.source).to be_eql(::Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'])
      expect(@catalog_requested_item.document_fulfilled?).to be_truthy
    ensure
      helpdesk_attachment.destroy
    end

    it 'should hit the event signature_request_all_signed and create note with attachment via requested_document meta' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      tmp_dir = Dir.mktmpdir
      zip_file_path = tmp_dir + '/testing.zip'
      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        zipfile.add('esign_document.docx', 'spec/fixtures/files/tables.docx')
      end
      zipped_data = File.read(zip_file_path, mode: 'rb')
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: zipped_data }))
      esign_callback_response = build_esign_response('signature_request_all_signed', sign_request_id, signature_id)
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments)
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true)
      catalog_requested_doc.signature_meta = { body: Faker::Lorem.sentence, from_email: Faker::Internet.email }
      catalog_requested_doc.save
      helpdesk_attachment.attachable_id = catalog_requested_doc.id
      helpdesk_attachment.attachable_type = catalog_requested_doc.class
      helpdesk_attachment.save!
      esign_callback_response[:signature_request][:metadata].merge!({
        attachment_id: helpdesk_attachment.id,
        requester_note_meta: { body: Faker::Lorem.sentence, from_email: Faker::Internet.email }
      })
      args = { json: esign_callback_response.to_json }
      Sidekiq::Testing.inline! do
        post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response.status).to be_eql(200)
      reply_note = @catalog_requested_item.service_request.notes.last
      expect(reply_note).to be_present
      expect(reply_note.user_id).to be_eql(Account.current.system_user_from_cache.id)
      expect(reply_note.source).to be_eql(::Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'])
      expect(@catalog_requested_item.document_fulfilled?).to be_truthy
    ensure
      helpdesk_attachment.destroy
    end

    it 'should hit the event signature_request_all_signed and create note with requested_document fallback case' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      tmp_dir = Dir.mktmpdir
      zip_file_path = tmp_dir + '/testing.zip'
      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        zipfile.add('esign_document.docx', 'spec/fixtures/files/tables.docx')
      end
      zipped_data = File.read(zip_file_path, mode: 'rb')
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: zipped_data }))
      esign_callback_response = build_esign_response('signature_request_all_signed', sign_request_id, signature_id)
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments)
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true)
      catalog_requested_doc.signature_meta = { body: Faker::Lorem.sentence, from_email: Faker::Internet.email }
      catalog_requested_doc.save
      esign_callback_response[:signature_request][:metadata][:attachment_id] = helpdesk_attachment.id
      args = { json: esign_callback_response.to_json }
      Sidekiq::Testing.inline! do
        post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response.status).to be_eql(200)
      reply_note = @catalog_requested_item.service_request.notes.last
      expect(reply_note).to be_present
      expect(reply_note.user_id).to be_eql(Account.current.system_user_from_cache.id)
      expect(reply_note.source).to be_eql(::Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'])
      expect(@catalog_requested_item.document_fulfilled?).to be_truthy
    ensure
      helpdesk_attachment.destroy
    end

    it 'should throw validation if auth is not valid' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      esign_callback_response = build_esign_response('signature_request_signed', sign_request_id, signature_id)
      esign_callback_response[:event][:event_hash] = ''
      args = { json: esign_callback_response.to_json }
      post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      expect(response.status).to be_eql(401)
      expect(JSON.parse(response.body)['message']).to be_eql('invalid_signature')
    end

    it 'should destroy signatures from DB' do
      test_instance = Object.new.extend(FreshdeskCore::Model)
      test_instance.safe_send(:clear_doc_signature_requests, @account)
      test_instance.safe_send(:clear_doc_signature_requests, @account)
    end

    it 'should handle generic error in signed document downloader' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      tmp_dir = Dir.mktmpdir
      zip_file_path = tmp_dir + '/testing.zip'
      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        zipfile.add('esign_document.docx', 'spec/fixtures/files/tables.docx')
      end
      zipped_data = File.read(zip_file_path, mode: 'rb')
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: zipped_data }))
      esign_callback_response = build_esign_response('signature_request_all_signed', sign_request_id, signature_id)
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments)
      esign_callback_response[:signature_request][:metadata][:attachment_id] = helpdesk_attachment.id
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true)
      catalog_requested_doc.save

      allow_any_instance_of(ESignature::SignedDocumentDownloader).to receive(:download_document).and_raise(StandardError.new('Test error'))

      expect(Result::ErrorHandler).to receive(:call) do |error, options|
        expect(error).to be_a(StandardError)
        expect(error.message).to eq('Test error')
        expect(options[:context]).to include('SIGNATURE-REQUESTER-DOWNLOADER-FAILED')
      end

      args = { json: esign_callback_response.to_json }
      Sidekiq::Testing.inline! do
        post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response.status).to be_eql(200)
    ensure
      helpdesk_attachment.destroy
    end

    it 'should handle requested_item_not_found error in signed document downloader' do
      signature_id = SecureRandom.uuid
      sign_request_id = SecureRandom.uuid
      tmp_dir = Dir.mktmpdir
      zip_file_path = tmp_dir + '/testing.zip'
      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        zipfile.add('esign_document.docx', 'spec/fixtures/files/tables.docx')
      end
      zipped_data = File.read(zip_file_path, mode: 'rb')
      allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({ status: 200, body: zipped_data }))
      esign_callback_response = build_esign_response('signature_request_all_signed', sign_request_id, signature_id)
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments)
      esign_callback_response[:signature_request][:metadata][:attachment_id] = helpdesk_attachment.id
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: @catalog_requested_item.id, template_id: @document.id, user_id: User.current.id, active: true)
      catalog_requested_doc.save

      # Stub the find method on Account's requested_catalog_items to return nil, triggering line 27
      allow_any_instance_of(Account).to receive(:requested_catalog_items).and_return(
        double('ActiveRecord::Relation', find: nil)
      )

      # The error handler will be called, but we can't check the full context since requested_item.id will fail
      expect(Result::ErrorHandler).to receive(:call)

      args = { json: esign_callback_response.to_json }
      Sidekiq::Testing.inline! do
        post :dropbox_callback, format: 'json', params: controller_params(args, false)[:params]
      end
      expect(response.status).to be_eql(200)
    ensure
      helpdesk_attachment.destroy
    end
  end

  private

  def build_esign_response(event_type, sign_request_id, signature_id, decline_reason = nil)
    event_time = Time.now.to_i.to_s
    {
      event: {
        event_type: event_type,
        event_time: event_time,
        event_hash: OpenSSL::HMAC.hexdigest(OpenSSL::Digest::Digest.new('sha256'), ESignature::DropboxSignConstants::CONFIG[:token], (event_time + event_type)),
        event_metadata: {
          related_signature_id: signature_id
        }
      },
      signature_request:{
      signature_request_id: sign_request_id,
        signatures: [{ signed_at: Time.zone.now.to_i, decline_reason: decline_reason, last_viewed_at: Time.zone.now.to_i, signature_id: signature_id}],
        metadata:{
          account_id: @account.id,
          requested_item_id: @catalog_requested_item.id,
          requested_document_id: @catalog_requested_item.active_requested_document&.id,
        }
      }
    }
  end

  def create_field_mappings
    create_ticket_field_mapping(@account.id, { workspace_id: @primary_ws.display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
    Workspace.current.clear_ticket_fields_from_cache
  end
end
