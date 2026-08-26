# frozen_string_literal: true
require_relative '../../../../../spec/spec_helper'
require_relative '../../document_generator_helper'

RSpec.describe DocumentGenerator::RequestedDocumentsController, type: :controller do
  routes { DocumentGenerator::Engine.routes }
  include(WorkspaceHelper)
  include DocumentGeneratorHelper
  include ChatbotSettingsHelper

  before do
    setup
    allow(controller).to receive(:check_privilege).and_return(true)
    allow(controller).to receive(:api_current_user).and_return(@user)
    allow(controller).to receive(:verify_ticket_permission).and_return(true)
    allow_any_instance_of(Catalog::RequestedDocument).to receive(:viewable?).and_return(true)
    allow_any_instance_of(Catalog::RequestedDocument).to receive(:generatable?).and_return(true)
  end
  before_all do
    # Stub S3: default WebMock allowed list includes fserv.com S3 only, not fs-attachment-test.s3.amazonaws.com
    # (that host is only allowed when enable_webmock_s3 / unstub_s3 is used). CI uses AWS S3 → unregistered
    # request. Locally, config often uses fserv-local-us-east-1-test-bucket.s3.fserv.com → allowed → passes.
    stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
    setup_objects
  end

  def setup
    super
    @requested_document = build_requested_document(template_id: @document.id, user_id: @user.id, requested_item_id: @requested_item.id, active: true, status: :signature_awaiting)
    @signature_request = build_signature_request(requested_item_id: @requested_item.id, sign_request_id: @requested_document.signature_request_id)
    @signature_usage = build_signature_usage(@requested_item, {signature_request_id:  @requested_document.signature_request_id})
  end

  def setup_objects
    stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
    stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)

    @workspace = Workspace.current || create_workspace
    @account = Account.current
    @user = @agent.make_current
    build_doc_template(name: 'Test Document', workspace_id: @workspace.display_id, attachment: true)
    @document.build_form(name: 'Test Form', account_id: @account.id).save!
    @catalog_item = build_catalog_item(workspace_id: @workspace.display_id, template_id: @document.id)
    @requested_item = build_requested_item(workspace_id: @workspace.display_id, catalog_item_id: @catalog_item.id)
  end

  def teardown_objects
    stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
    stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)

    @catalog_item.try(:destroy)
    @requested_item.try(:destroy)
    @signature_request.try(:destroy)
    @document.destroy
  end

  describe 'GET #index' do
    let!(:doc1) do
      build_requested_document(
        template_id: @document.id,
        user_id: @user.id,
        requested_item_id: @requested_item.id,
        active: true,
        status: :signature_awaiting
      )
    end

    let!(:doc2) do
      build_requested_document(
        template_id: @document.id,
        user_id: @user.id,
        requested_item_id: @requested_item.id,
        active: true,
        status: :completed
      )
    end

    let(:parsed_response) { JSON.parse(response.body) }

    context 'when requesting multiple documents' do
      it 'returns all requested documents' do
        get :index, format: :json, params: { ids: "#{doc1.id},#{doc2.id}" }
        expect(response).to have_http_status(:ok)
        expect(parsed_response['documents']).to be_an(Array)
        expect(parsed_response['documents'].length).to eq(2)
        expect(parsed_response['documents'].map { |d| d['id'] }).to contain_exactly(doc1.id, doc2.id)
      end

      it 'handles ids with spaces correctly' do
        get :index, format: :json, params: { ids: "#{doc1.id} , #{doc2.id}" }
        expect(response).to have_http_status(:ok)
        expect(parsed_response['documents'].length).to eq(2)
      end
    end

    context 'when requesting a single document' do
      it 'returns the document' do
        get :index, format: :json, params: { ids: doc1.id.to_s }
        expect(response).to have_http_status(:ok)
        expect(parsed_response['documents'].length).to eq(1)
        expect(parsed_response['documents'].first['id']).to eq(doc1.id)
      end

      it 'returns all expected keys in the response' do
        get :index, format: :json, params: { ids: doc1.id.to_s }
        expect(response).to have_http_status(:ok)

        document = parsed_response['documents'].first
        expected_keys = %w[id active status requested_item_id document_template_id requester_id
                           version ticket_id created_at updated_at attachment]

        expect(document.keys).to include(*expected_keys)
        expect(document.values_at('id', 'active', 'requested_item_id', 'document_template_id',
                                   'requester_id', 'version')).to eq([doc1.id, doc1.active,
                                   doc1.requested_item_id, doc1.template_id, doc1.user_id, doc1.version_id])
      end
    end

    context 'with include parameters' do
      it 'includes requester details when specified' do
        get :index, format: :json, params: { ids: doc1.id.to_s, include: 'requester' }
        expect(response).to have_http_status(:ok)
        expect(parsed_response['documents'].first).to have_key('requester')
      end

      it 'includes storage_meta when specified' do
        doc1.update(storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'], storage_status: Catalog::RequestedDocument.storage_statuses[:upload_success], meta: { storage_meta: { actual_storage_path: '/test/path' } })
        get :index, format: :json, params: { ids: doc1.id.to_s, include: 'storage_meta' }
        expect(response).to have_http_status(:ok)
        expect(parsed_response['documents'].first).to have_key('storage_meta')
        expect(parsed_response['documents'].first['storage_meta'].keys).to eq(%w[storage_app_name storage_file_path storage_status storage_dynamic_folder_path])
      end

      it 'does not includes storage_meta details when specified without storage_app_id' do
        get :index, format: :json, params: { ids: doc2.id.to_s, include: 'storage_meta' }
        expect(response).to have_http_status(:ok)
        expect(parsed_response['documents'].first).not_to have_key('storage_meta')
      end

      it 'includes multiple fields when specified' do
        doc1.update(storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'], storage_status: Catalog::RequestedDocument.storage_statuses[:upload_success], meta: { storage_meta: { actual_storage_path: '/test/path' } })
        get :index, format: :json, params: { ids: doc1.id.to_s, include: 'requester,storage_meta' }
        expect(response).to have_http_status(:ok)
        expect(parsed_response['documents'].first).to have_key('requester')
        expect(parsed_response['documents'].first).to have_key('storage_meta')
        expect(parsed_response['documents'].first['storage_meta'].keys).to eq(%w[storage_app_name storage_file_path storage_status storage_dynamic_folder_path])
      end

      it 'handles include with spaces correctly' do
        doc1.update(storage_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'], storage_status: Catalog::RequestedDocument.storage_statuses[:upload_success], meta: { storage_meta: { actual_storage_path: '/test/path' } })
        get :index, format: :json, params: { ids: doc1.id.to_s, include: 'requester , storage_meta' }
        expect(response).to have_http_status(:ok)
        expect(parsed_response['documents'].first).to have_key('requester')
        expect(parsed_response['documents'].first).to have_key('storage_meta')
        expect(parsed_response['documents'].first['storage_meta'].keys).to eq(%w[storage_app_name storage_file_path storage_status storage_dynamic_folder_path])
      end
    end

    context 'with access control' do
      it 'filters out documents user does not have access to' do
        allow_any_instance_of(Catalog::RequestedDocument).to receive(:viewable?) { |doc| doc.id == doc1.id }
        get :index, format: :json, params: { ids: "#{doc1.id},#{doc2.id}" }
        expect(response).to have_http_status(:ok)
        expect(parsed_response['documents'].length).to eq(1)
        expect(parsed_response['documents'].first['id']).to eq(doc1.id)
      end

      it 'returns empty array when all documents are not accessible' do
        allow_any_instance_of(Catalog::RequestedDocument).to receive(:viewable?).and_return(false)
        get :index, format: :json, params: { ids: doc1.id.to_s }
        expect(response).to have_http_status(:ok)
        expect(parsed_response['documents']).to eq([])
      end
    end

    context 'when documents do not exist' do
      it 'returns empty array' do
        get :index, format: :json, params: { ids: '999999,888888' }
        expect(response).to have_http_status(:ok)
        expect(parsed_response['documents']).to eq([])
      end
    end

    context 'with invalid ids parameter' do
      it 'returns bad request when ids is missing' do
        get :index, format: :json, params: {}
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['message']).to be_present
      end

      it 'returns bad request when ids is blank' do
        get :index, format: :json, params: { ids: '' }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['message']).to be_present
      end

      it 'returns bad request when ids contain non-numeric values' do
        get :index, format: :json, params: { ids: 'abc,123' }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['message']).to be_present
      end

      it 'returns bad request when ids contain blank values after split' do
        get :index, format: :json, params: { ids: '123,,456' }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['message']).to be_present
      end

      it 'returns bad request when ids exceed MAX_PER_PAGE limit' do
        too_many_ids = (1..31).to_a.join(',')
        get :index, format: :json, params: { ids: too_many_ids }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['message']).to be_present
      end
    end

    context 'with invalid include parameter' do
      it 'returns bad request when include contains invalid values' do
        get :index, format: :json, params: { ids: doc1.id.to_s, include: 'invalid_value' }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['message']).to be_present
      end

      it 'returns bad request when include contains both valid and invalid values' do
        get :index, format: :json, params: { ids: doc1.id.to_s, include: 'requester,invalid_value' }
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['message']).to be_present
      end
    end
  end

  describe 'GET #signature_requests' do
    context 'when requested document exists and is active' do
      it 'returns signature requests successfully' do
        get :signature_requests, format: 'json',  params: { id: @requested_document.id }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('signature_requests')
      end
    end

    context 'when requested document is inactive' do
      before do
        @requested_document.update(active: false)
      end

      it 'returns an error for invalid document state' do
        get :signature_requests, format: 'json',  params: { id: @requested_document.id }
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include('Invalid Document State')
      end
    end

    context 'when requested document does not exist' do
      it 'returns a 404 error' do
        get :signature_requests, format: 'json',  params: { id: 'nonexistent_id' }
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when signature request ID is missing' do
      before do
        @requested_document.update(signature_request_id: nil)
      end

      it 'returns an error for missing signature request ID' do
        get :signature_requests, format: 'json',  params: { id: @requested_document.id }
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include('Signature request ID is missing')
      end
    end
  end

  describe 'POST #cancel' do
    context 'when requested document exists and can be canceled' do
      it 'cancels the requested document successfully' do
        allow_any_instance_of(HttpBaseProxy).to receive(:call).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({status: 200}))
        post :cancel, format: 'json',  params: { id: @requested_document.id }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(@requested_document.id.to_s)
      end
    end

    context 'when requested document cannot be canceled' do
      before do
        @requested_document.update(status: :signature_cancelled)
      end

      it 'returns an error for cancellation failure' do
        post :cancel, format: 'json',  params: { id: @requested_document.id }
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include('error')
      end
    end

    context 'when requested document does not exist' do
      it 'returns a 404 error' do
        post :cancel, format: 'json',  params: { id: 'nonexistent_id' }
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when requested document esign provider is dropboxsign_esign' do
      before do
        @requested_document.update(esign_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['dropboxsign_esign'])
      end

      it 'cancels the requested document successfully' do
        allow_any_instance_of(ESignature::MarketplaceSignService).to receive(:cancel_signature_request).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({status: 200}))
        post :cancel, format: 'json',  params: { id: @requested_document.id }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(@requested_document.id.to_s)
      end
    end

    context 'when requested document esign provider is adobesign_esign' do
      before do
        @requested_document.update(esign_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['adobesign_esign'])
      end

      it 'cancels the requested document successfully' do
        allow_any_instance_of(ESignature::MarketplaceSignService).to receive(:cancel_signature_request).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({status: 200}))
        post :cancel, format: 'json',  params: { id: @requested_document.id }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(@requested_document.id.to_s)
      end
    end

    context 'when requested document esign provider is docusign_esign' do
      before do
        @requested_document.update(esign_app_id: MarketplaceConfig::MKP_EXTENSION_IDS['docusign_esign'])
      end

      it 'cancels the requested document successfully' do
        allow_any_instance_of(ESignature::MarketplaceSignService).to receive(:cancel_signature_request).and_return(DocumentGeneratorHelper::MockDropBoxResponse.new({status: 200}))
        post :cancel, format: 'json',  params: { id: @requested_document.id }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(@requested_document.id.to_s)
      end
    end
  end

  describe 'PUT #update' do

    let(:esign_apps) { [{id: '10501', name: 'Test App'}] }

    it 'updates document esign app id' do
      allow_any_instance_of(DocumentGenerator::RequestedDocumentsController).to receive(:installed_esign_apps).and_return(esign_apps)
      build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @requested_document.id, attachable_type: 'Catalog::RequestedDocument' })
      put :update, format: 'json', params: { id: @requested_document.id, esign_app_id: esign_apps.first[:id] }
      expect(response).to have_http_status(:ok)
    end

    it 'should not update document with invalid esign app id' do
      allow_any_instance_of(DocumentGenerator::RequestedDocumentsController).to receive(:installed_esign_apps).and_return(esign_apps)
      put :update, format: 'json', params: { id: @requested_document.id, esign_app_id: 123 }
      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['error']).to eq(I18n.t('js_translations.document_template.invalid_e_sign_provider'))
    end

    it 'update requested document fails' do
      allow_any_instance_of(DocumentGenerator::RequestedDocumentsController).to receive(:installed_esign_apps).and_return(esign_apps)
      allow_any_instance_of(Catalog::RequestedDocument).to receive(:update).and_return(false)
      put :update, format: 'json', params: { id: @requested_document.id, esign_app_id: 10501 }
      expect(response).to have_http_status(:internal_server_error)
    end

    it 'updates signature_meta with reply_note when provided' do
      allow_any_instance_of(DocumentGenerator::RequestedDocumentsController).to receive(:installed_esign_apps).and_return(esign_apps)
      build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: @requested_document.id, attachable_type: 'Catalog::RequestedDocument' })
      reply_note = {
        body: 'This is a reply note',
        from_email: 'test@example.com',
        cc_emails: ['cc1@example.com'],
        bcc_emails: ['bcc1@example.com']
      }
      put :update, format: 'json', params: {
        id: @requested_document.id,
        esign_app_id: 10501,
        requested_document: {
          reply_note: reply_note
        }
      }
      expect(response).to have_http_status(:ok)
      @requested_document.reload
      expect(@requested_document.signature_meta).to include(reply_note.stringify_keys)
    end
  end

  describe 'GET #show' do
    it 'gets the document' do
      allow_any_instance_of(Catalog::RequestedDocument).to receive(:presigned_url).and_return(nil)
      get :show, format: 'json', params: { id: @requested_document.id }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['id']).to eq(@requested_document.id)
    end

    it 'document not accessible' do
      allow_any_instance_of(Catalog::RequestedDocument).to receive(:viewable?).and_return(false)
      get :show, format: 'json', params: { id: @requested_document.id }

      expect(response).to have_http_status(403)
    end
  end

  describe 'PUT #update_status' do
    context 'when document exists' do
      it 'updates document status completed' do
        mock_s3_object = double('S3Object', get: double('GetResponse', body: StringIO.new('fake file content')))

        allow(CloudAdapter::Storage).to receive(:get_object).and_return(mock_s3_object)
        put :update_status, format: 'json', params: { id: @requested_document.id, status: 'completed', meta: { completed_file_url: 's3_key' } }

        expect(response).to have_http_status(:ok)
        expect(@requested_document.reload.status).to eq('completed')
      end

      it 'updates document status completed with custom reply note' do
        mock_s3_object = double('S3Object', get: double('GetResponse', body: StringIO.new('fake file content')))
        allow(CloudAdapter::Storage).to receive(:get_object).and_return(mock_s3_object)
        reply_note = {
          body: 'This is a reply note',
          from_email: 'test@example.com',
          cc_emails: ['cc1@example.com'],
          bcc_emails: ['bcc1@example.com']
        }
        @requested_document.add_signature_meta(reply_note)
        @requested_document.save!
        put :update_status, format: 'json', params: { id: @requested_document.id, status: 'completed', meta: { completed_file_url: 's3_key' } }
        @requested_document.reload
        expect(response).to have_http_status(:ok)
        expect(@requested_document.reload.status).to eq('completed')
        expect(@requested_document.note.note_body.body).to eq(reply_note[:body])
      end

      it 'updates document status completed with default reply note' do
        mock_s3_object = double('S3Object', get: double('GetResponse', body: StringIO.new('fake file content')))
        allow(CloudAdapter::Storage).to receive(:get_object).and_return(mock_s3_object)
        @requested_document.meta = nil
        @requested_document.save!
        put :update_status, format: 'json', params: { id: @requested_document.id, status: 'completed', meta: { completed_file_url: 's3_key' } }
        expect(response).to have_http_status(:ok)
        expect(@requested_document.reload.status).to eq('completed')
      end

      it 'updates document status failed' do
        allow_any_instance_of(DocumentGenerator::Services::DocumentStatusUpdate).to receive(:fulfill_document).and_raise(StandardError.new('test'))
        put :update_status, format: 'json', params: { id: @requested_document.id, status: 'completed', meta: { completed_file_url: 's3_key' } }

        expect(response).to have_http_status(:unprocessable_entity)
      end

      it 'updates document status signature_initiation_failed' do
        error_code = 'there was some error'
        put :update_status, format: 'json', params: { id: @requested_document.id, status: 'signature_initiation_failed', meta: { error_code: error_code } }

        expect(response).to have_http_status(:ok)
        expect(@requested_document.reload.status).to eq('signature_initiation_failed')
        expect(@requested_document.reload.signature_meta['error_code']).to eq(error_code)
      end

      it 'does not update when blank message' do
        put :update_status, format: 'json', params: { id: @requested_document.id, status: 'signature_initiation_failed', meta: { error_code: '' } }

        expect(response).to have_http_status(:ok)
        expect(@requested_document.reload.status).to eq('signature_initiation_failed')
        expect(@requested_document.reload.signature_meta['error_code']).to be_nil
      end

      it 'updates document status signature_awaiting' do
        put :update_status, format: 'json', params: { id: @requested_document.id, status: 'signature_awaiting', meta: { error_code: 'there was some error' } }

        expect(response).to have_http_status(:ok)
        expect(@requested_document.reload.status).to eq('signature_awaiting')
      end

      it 'does not update wrong status' do
        put :update_status, format: 'json', params: { id: @requested_document.id, status: 'wrong status', meta: { error_code: 'there was some error' } }

        expect(response).to have_http_status(:bad_request)
      end

      it 'does not update when status is terminal' do
        @requested_document.status_completed!

        put :update_status, format: 'json', params: { id: @requested_document.id, status: 'signature_awaiting', meta: { error_code: 'there was some error' } }

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe 'after_update_commit :send_event_to_rts' do
    it 'sends event to rts with error message' do
      create_chatbot_setting unless @account.chatbot_setting
      @agent.make_current
      # Stub Rts::Sender to prevent real HTTP call
      rts_sender_double = double('Rts::Sender', call: double('response', success?: true))
      stub_const('Rts::Sender', Class.new)
      allow(Rts::Sender).to receive(:new).and_return(rts_sender_double)

      expect_any_instance_of(Catalog::RequestedDocument).to receive(:send_event_to_rts).and_call_original
      @requested_document.add_signature_meta(error_code: 'test')
      @requested_document.status = 0
      @requested_document.save!
    end

    it 'logs error if RTS sending fails' do
      create_chatbot_setting unless @account.chatbot_setting
      @agent.make_current
      # Prepare logger and Rts::Sender stubs
      mock_logger = double('Logger', info: true, error: true, warn: true)
      allow(Rails).to receive(:logger).and_return(mock_logger)
      rts_response = double('RtsResponse', success?: false)
      stub_const('Rts::Sender', Class.new)
      allow(Rts::Sender).to receive(:new).and_return(rts_response)
      allow(rts_response).to receive(:call).and_return(rts_response)

      expect(mock_logger).to receive(:error).with(/RTS Message Sending Failed/)
      @requested_document.send_event_to_rts
    end

    it 'sends event to rts without error message' do
      create_chatbot_setting unless @account.chatbot_setting
      @agent.make_current
      # Stub Rts::Sender to prevent real HTTP call
      rts_sender_double = double('Rts::Sender', call: double('response', success?: true))
      stub_const('Rts::Sender', Class.new)
      allow(Rts::Sender).to receive(:new).and_return(rts_sender_double)

      expect_any_instance_of(Catalog::RequestedDocument).to receive(:send_event_to_rts).and_call_original
      @requested_document.meta = {}
      @requested_document.status = 0
      @requested_document.save!
    end

    it 'should not send event to rts if user is blank' do
      allow(User).to receive(:current).and_return(nil)
      @requested_document.update(status: 0)
    end
  end

  describe 'after_destroy_commit :delete_helpdesk_note' do
    context 'when requested document without note is destroyed' do
      it 'does not raise an error' do
        requested_document = build_requested_document(template_id: @document.id, user_id: @user.id, requested_item_id: @requested_item.id, note_id: nil, active: true, status: :signature_awaiting)
        expect { requested_document.destroy }.not_to raise_error
      end
    end
  end

  describe 'DELETE #destroy' do
    before do
      allow_any_instance_of(Catalog::RequestedDocument).to receive(:deletable?).and_return(true)
    end

    it 'sets skip_note_deletion and returns no_content on success' do
      expect_any_instance_of(Catalog::RequestedDocument).to receive(:skip_note_deletion=).with(true).and_call_original
      delete :destroy, format: :json, params: { id: @requested_document.id }
      expect(response).to have_http_status(:no_content)
    end

    it 'renders errors when destroy fails' do
      allow_any_instance_of(Catalog::RequestedDocument).to receive(:destroy).and_return(false)
      delete :destroy, format: :json, params: { id: @requested_document.id }
      expect(response).to have_http_status(:internal_server_error)
    end
  end

  describe 'POST #bulk_download' do
    let(:parsed_response) { JSON.parse(response.body) }

    context 'validate_bulk_action_params' do
      it 'returns bad_request when ids is blank' do
        post :bulk_download, format: :json, params: {}
        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['message']).to be_present
      end

      it 'returns bad_request when ids is empty string' do
        post :bulk_download, format: :json, params: { ids: '' }
        expect(response).to have_http_status(:bad_request)
      end

      it 'returns bad_request when ids contain non-numeric values' do
        post :bulk_download, format: :json, params: { ids: 'abc,123' }
        expect(response).to have_http_status(:bad_request)
      end

      it 'returns bad_request when ids contain blank values after split' do
        post :bulk_download, format: :json, params: { ids: '1,,2' }
        expect(response).to have_http_status(:bad_request)
      end

      it 'accepts ids as comma-separated string' do
        allow(DocumentGenerator::BulkActionsUtils).to receive(:filter_documents).with([@requested_document.id.to_s], privilege: :view_requested_document).and_return(accessible_ids: [], inaccessible_ids: [@requested_document.id])
        post :bulk_download, format: :json, params: { ids: @requested_document.id.to_s }
        expect(DocumentGenerator::BulkActionsUtils).to have_received(:filter_documents).with([@requested_document.id.to_s], privilege: :view_requested_document)
      end

      it 'accepts ids as array' do
        allow(DocumentGenerator::BulkActionsUtils).to receive(:filter_documents).and_return(accessible_ids: [], inaccessible_ids: [@requested_document.id])
        post :bulk_download, format: :json, params: { ids: [@requested_document.id] }
        expect(DocumentGenerator::BulkActionsUtils).to have_received(:filter_documents).with([@requested_document.id], privilege: :view_requested_document)
      end
    end

    context 'when user has accessible documents' do
      it 'enqueues BulkDownloadWorker and returns accepted with request_id' do
        allow(DocumentGenerator::BulkActionsUtils).to receive(:filter_documents).and_return(accessible_ids: [@requested_document.id], inaccessible_ids: [])
        allow(DocumentGenerator::BulkActionsUtils).to receive(:enqueue_download_worker).with([@requested_document.id]).and_return('job-123')
        allow(DocumentGenerator::BulkActionsUtils).to receive(:build_download_response).with('job-123').and_return(data: { status: 'processing', request_id: 'job-123' }, status: :accepted)

        post :bulk_download, format: :json, params: { ids: @requested_document.id.to_s }

        expect(response).to have_http_status(:accepted)
        expect(parsed_response['status']).to eq('processing')
        expect(parsed_response['request_id']).to eq('job-123')
        expect(DocumentGenerator::BulkActionsUtils).to have_received(:enqueue_download_worker).with([@requested_document.id])
      end
    end

    context 'when user has no accessible documents' do
      it 'does not enqueue worker and returns accepted with nil request_id' do
        allow(DocumentGenerator::BulkActionsUtils).to receive(:filter_documents).and_return(accessible_ids: [], inaccessible_ids: [@requested_document.id])
        allow(DocumentGenerator::BulkActionsUtils).to receive(:enqueue_download_worker)
        allow(DocumentGenerator::BulkActionsUtils).to receive(:build_download_response).and_call_original

        post :bulk_download, format: :json, params: { ids: @requested_document.id.to_s }

        expect(response).to have_http_status(:accepted)
        expect(parsed_response['status']).to eq('processing')
        expect(parsed_response['request_id']).to be_nil
        expect(DocumentGenerator::BulkActionsUtils).not_to have_received(:enqueue_download_worker)
      end

      it 'calls build_download_response with nil when accessible_ids is empty' do
        allow(DocumentGenerator::BulkActionsUtils).to receive(:filter_documents).and_return(accessible_ids: [], inaccessible_ids: [@requested_document.id])
        allow(DocumentGenerator::BulkActionsUtils).to receive(:build_download_response).and_call_original

        post :bulk_download, format: :json, params: { ids: @requested_document.id.to_s }

        expect(DocumentGenerator::BulkActionsUtils).to have_received(:build_download_response).with(nil)
      end
    end

    context 'when user has mixed accessible and inaccessible documents' do
      it 'enqueues worker only for accessible ids and returns accepted' do
        allow(DocumentGenerator::BulkActionsUtils).to receive(:filter_documents).and_return(accessible_ids: [@requested_document.id], inaccessible_ids: [99_999])
        allow(DocumentGenerator::BulkActionsUtils).to receive(:enqueue_download_worker).with([@requested_document.id]).and_return('job-456')
        allow(DocumentGenerator::BulkActionsUtils).to receive(:build_download_response).with('job-456').and_return(data: { status: 'processing', request_id: 'job-456' }, status: :accepted)

        post :bulk_download, format: :json, params: { ids: "#{@requested_document.id},99999" }

        expect(response).to have_http_status(:accepted)
        expect(DocumentGenerator::BulkActionsUtils).to have_received(:enqueue_download_worker).with([@requested_document.id])
      end
    end
  end

  describe 'DELETE #bulk_destroy' do
    let(:parsed_response) { JSON.parse(response.body) }

    context 'validate_bulk_action_params' do
      it 'returns bad_request when ids is blank' do
        delete :bulk_destroy, format: :json, params: {}
        expect(response).to have_http_status(:bad_request)
      end

      it 'returns bad_request when ids is empty string' do
        delete :bulk_destroy, format: :json, params: { ids: '' }
        expect(response).to have_http_status(:bad_request)
      end

      it 'returns bad_request when ids contain non-numeric values' do
        delete :bulk_destroy, format: :json, params: { ids: '1,abc' }
        expect(response).to have_http_status(:bad_request)
      end

      it 'returns bad_request when ids contain blank values after split' do
        delete :bulk_destroy, format: :json, params: { ids: '1,,2' }
        expect(response).to have_http_status(:bad_request)
      end

      it 'accepts ids as array' do
        allow(DocumentGenerator::BulkActionsUtils).to receive(:filter_documents).and_return(accessible_ids: [], inaccessible_ids: [@requested_document.id])
        allow(DocumentGenerator::BulkActionsUtils).to receive(:build_destroy_response).and_return(
          data: { status: 'failed', total_count: 1, success_count: 0, failed_count: 1 }, status: :bad_request
        )
        delete :bulk_destroy, format: :json, params: { ids: [@requested_document.id] }
        expect(DocumentGenerator::BulkActionsUtils).to have_received(:filter_documents).with([@requested_document.id], privilege: :delete_requested_document)
      end
    end

    context 'when all documents are accessible' do
      it 'enqueues BulkDestroyWorker and returns ok with success counts' do
        allow(DocumentGenerator::BulkActionsUtils).to receive(:filter_documents).and_return(accessible_ids: [@requested_document.id], inaccessible_ids: [])
        allow(DocumentGenerator::BulkActionsUtils).to receive(:enqueue_destroy_worker).with([@requested_document.id])
        allow(DocumentGenerator::BulkActionsUtils).to receive(:build_destroy_response).and_return(
          data: { status: 'success', total_count: 1, success_count: 1, failed_count: 0 },
          status: :ok
        )

        delete :bulk_destroy, format: :json, params: { ids: @requested_document.id.to_s }

        expect(response).to have_http_status(:ok)
        expect(parsed_response['status']).to eq('success')
        expect(parsed_response['success_count']).to eq(1)
        expect(parsed_response['failed_count']).to eq(0)
        expect(DocumentGenerator::BulkActionsUtils).to have_received(:enqueue_destroy_worker).with([@requested_document.id])
      end
    end

    context 'when no documents are accessible' do
      it 'does not enqueue worker and returns bad_request with failed status' do
        allow(DocumentGenerator::BulkActionsUtils).to receive(:filter_documents).and_return(accessible_ids: [], inaccessible_ids: [@requested_document.id])
        allow(DocumentGenerator::BulkActionsUtils).to receive(:build_destroy_response).and_return(
          data: { status: 'failed', total_count: 1, success_count: 0, failed_count: 1, errors: { ids: [@requested_document.id], code: 'access_denied', message: 'You are not authorized to perform this action' } },
          status: :bad_request
        )

        delete :bulk_destroy, format: :json, params: { ids: @requested_document.id.to_s }

        expect(response).to have_http_status(:bad_request)
        expect(parsed_response['status']).to eq('failed')
        expect(parsed_response['failed_count']).to eq(1)
        expect(DocumentGenerator::BulkActionsUtils).not_to receive(:enqueue_destroy_worker)
      end
    end

    context 'when some documents are accessible and some not' do
      it 'enqueues worker for accessible only and returns multi_status' do
        allow(DocumentGenerator::BulkActionsUtils).to receive(:filter_documents).and_return(accessible_ids: [@requested_document.id], inaccessible_ids: [99_999])
        allow(DocumentGenerator::BulkActionsUtils).to receive(:enqueue_destroy_worker).with([@requested_document.id])
        allow(DocumentGenerator::BulkActionsUtils).to receive(:build_destroy_response).and_return(
          data: { status: 'success', total_count: 2, success_count: 1, failed_count: 1, errors: { ids: [99_999], code: 'access_denied', message: 'You are not authorized to perform this action' } },
          status: :multi_status
        )

        delete :bulk_destroy, format: :json, params: { ids: "#{@requested_document.id},99999" }

        expect(response).to have_http_status(:multi_status)
        expect(parsed_response['status']).to eq('success')
        expect(parsed_response['success_count']).to eq(1)
        expect(parsed_response['failed_count']).to eq(1)
        expect(parsed_response['errors']['ids']).to include(99_999)
        expect(DocumentGenerator::BulkActionsUtils).to have_received(:enqueue_destroy_worker).with([@requested_document.id])
      end
    end
  end
end
