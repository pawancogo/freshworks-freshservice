# frozen_string_literal: true
require 'spec_helper'

describe Channel::Device42::AttachmentsController, type: :controller do
  include AttachmentHelper
  include Cmdb::CmdbTestHelper
  include S3Helper

  setup :activate_authlogic

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
  end

  before(:each) do
    log_in(@agent)
    stub_attachment_virus_check
    stub_s3_writes
  end

  describe 'POST #create' do
    context 'when creating a draft attachment' do
      it 'creates a attachment in UserDraft state' do
        file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
        expect do
          post :create, params: { attachment: file }, format: :json
        end.to change { @account.attachments.standalone.count }.by(1)
        expect(response).to have_http_status(:success)
        attachment = @account.attachments.standalone.last
        expect(attachment.attachable_id).to be_nil
        expect(attachment.attachable_type).to eq('UserDraft')
        expect(attachment.content_file_name).to eq('attachment.txt')
      end

      it 'creates attachment with multipart form data' do
        file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
        post :create, params: { attachment: file }, format: :json
        expect(response).to have_http_status(:success)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['id']).to be_present
        expect(parsed_response['name']).to eq('attachment.txt')
      end

      it 'should not skip the virus detection validation' do
        file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
        post :create, params: { attachment: file }, format: :json
        expect(response).to have_http_status(:success)
        attachment = @account.attachments.standalone.last
        expect(attachment.skip_virus_detection).to be_falsey
      end
    end
  end

  describe 'PATCH #associate' do
    let!(:config_item) { create_config_item }
    let!(:file) { fixture_file_upload('/attachment.txt', 'text/plain', :binary) }
    let!(:standalone_attachment) do
      @account.attachments.standalone.create(
        content: file,
        description: 'Test attachment',
        account_id: @account.id
      )
    end

    context 'when associating attachment to Device (Device42 type)' do
      it 'successfully associates an attachment to Device type' do
        patch :associate, params: {
          id: standalone_attachment.id,
          attachable_type: 'Itam::Device',
          attachable_id: config_item.id
        }, format: :json
        expect(response).to have_http_status(:success)
        expect(response.body).to be_blank
        standalone_attachment.reload
        expect(standalone_attachment.attachable_id).to eq(config_item.id)
        expect(standalone_attachment.attachable_type).to eq('Itam::Device')
      end

      it 'updates attachment attachable_type and attachable_id' do
        patch :associate, params: {
          id: standalone_attachment.id,
          attachable_type: 'Itam::Device',
          attachable_id: config_item.id
        }, format: :json
        standalone_attachment.reload
        expect(standalone_attachment.attachable_id).to eq(config_item.id)
        expect(standalone_attachment.attachable_type).to eq('Itam::Device')
      end
    end

    context 'when attachment does not exist' do
      it 'returns 404 when attachment ID is invalid' do
        patch :associate, params: {
          id: 99999,
          attachable_type: 'Itam::Device',
          attachable_id: config_item.id
        }, format: :json
        expect(response).to have_http_status(:not_found)
      end

      it 'does not change attachment count when attachment not found' do
        expect do
          patch :associate, params: {
            id: 99999,
            attachable_type: 'Itam::Device',
            attachable_id: config_item.id
          }, format: :json
        end.not_to change { config_item.reload.attachments.count }
      end
    end

    context 'when invalid attachable type is provided' do
      it 'returns 400 when attachable_type is not allowed' do
        patch :associate, params: {
          id: standalone_attachment.id,
          attachable_type: 'InvalidType',
          attachable_id: config_item.id
        }, format: :json
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['errors']).to be_present
        expect(parsed_response['errors'].first['message']).to eq('Invalid attachable type')
      end
    end

    context 'when attachment is already associated' do
      let!(:associated_attachment) do
        @account.attachments.create(
          content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
          description: 'Already associated',
          account_id: @account.id,
          attachable_id: config_item.id,
          attachable_type: 'Itam::Device'
        )
      end

      it 'returns 404 when attachment is not standalone' do
        patch :associate, params: {
          id: associated_attachment.id,
          attachable_type: 'Itam::Device',
          attachable_id: config_item.id
        }, format: :json
        expect(response).to have_http_status(:not_found)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['code']).to eq('attachment_not_found')
      end
    end

    context 'when missing required parameters' do
      it 'returns 400 when attachable_type is missing' do
        patch :associate, params: {
          id: standalone_attachment.id,
          attachable_id: config_item.id
        }, format: :json
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['errors']).to be_present
        expect(parsed_response['errors'].first['message']).to eq('It should not be blank as this is a mandatory field')
      end

      it 'returns 400 when attachable_id is missing' do
        patch :associate, params: {
          id: standalone_attachment.id,
          attachable_type: 'Itam::Device'
        }, format: :json
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['errors']).to be_present
        expect(parsed_response['errors'].first['message']).to eq('It should not be blank as this is a mandatory field')
      end

      it 'returns 400 when both parameters are missing' do
        patch :associate, params: {
          id: standalone_attachment.id
        }, format: :json
        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'when database error occurs during association' do
      it 'returns 500 when StandardError is raised' do
        allow_any_instance_of(Helpdesk::Attachment).to receive(:update).and_raise(StandardError.new('Database error'))
        patch :associate, params: {
          id: standalone_attachment.id,
          attachable_type: 'Itam::Device',
          attachable_id: config_item.id
        }, format: :json
        expect(response).to have_http_status(:internal_server_error)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['code']).to eq('internal_server_error')
      end
    end

    context 'when attachable object does not exist' do
      it 'associates attachment even if attachable_id is invalid (no validation in controller)' do
        patch :associate, params: {
          id: standalone_attachment.id,
          attachable_type: 'Itam::Device',
          attachable_id: 99999
        }, format: :json
        expect(response).to have_http_status(:success)
        expect(response.body).to be_blank
        standalone_attachment.reload
        expect(standalone_attachment.attachable_type).to eq('Itam::Device')
        expect(standalone_attachment.attachable_id).to eq(99999)
      end
    end
  end

  describe 'GET #preview_attachment' do
    let!(:device42_attachment) do
      @account.attachments.create(
        content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
        description: 'Device42 attachment for preview',
        account_id: @account.id,
        attachable_type: 'Itam::Device',
        attachable_id: 123
      )
    end

    context 'when attachment exists' do
      before do
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
        allow_any_instance_of(Helpdesk::Attachment).to receive(:doc_generator_attachment?).and_return(false)
      end

      it 'returns attachment metadata in JSON format' do
        get :preview_attachment, params: { id: device42_attachment.id }, format: :json
        expect(response).to have_http_status(:success)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['attachment']).to be_present
        expect(parsed_response['attachment']['id']).to eq(device42_attachment.id)
        expect(parsed_response['attachment']['name']).to eq('attachment.txt')
        expect(parsed_response['attachment']['content_type']).to eq('text/plain')
      end

      it 'works with different Device42 attachment types' do
        rack_attachment = @account.attachments.create(
          content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
          description: 'Rack attachment',
          account_id: @account.id,
          attachable_type: 'Itam::Rack',
          attachable_id: 999
        )
        get :preview_attachment, params: { id: rack_attachment.id }, format: :json
        expect(response).to have_http_status(:success)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['attachment']['id']).to eq(rack_attachment.id)
      end

      it 'works with Building type attachment' do
        building_attachment = @account.attachments.create(
          content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
          description: 'Building attachment',
          account_id: @account.id,
          attachable_type: 'Itam::Building',
          attachable_id: 456
        )
        get :preview_attachment, params: { id: building_attachment.id }, format: :json
        expect(response).to have_http_status(:success)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['attachment']['id']).to eq(building_attachment.id)
      end
    end

    context 'when attachment does not exist' do
      it 'returns 404' do
        get :preview_attachment, params: { id: 99999 }, format: :json
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when Device42 feature is not enabled' do
      before do
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:itam_powered_from_device42?).and_return(false)
      end

      it 'returns 403 when trying to preview Device42 attachment without feature' do
        get :preview_attachment, params: { id: device42_attachment.id }, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe 'DELETE #destroy' do
    let!(:device42_attachment) do
      @account.attachments.create(
        content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
        description: 'Device42 attachment to delete',
        account_id: @account.id,
        attachable_type: 'Itam::Device',
        attachable_id: 123
      )
    end

    context 'when attachment exists' do
      it 'successfully deletes the attachment' do
        expect do
          delete :destroy, params: { id: device42_attachment.id }, format: :json
        end.to change { @account.attachments.count }.by(-1)
        expect(response).to have_http_status(:no_content)
        expect(response.body).to be_blank
      end

      it 'returns 204 No Content on successful deletion' do
        delete :destroy, params: { id: device42_attachment.id }, format: :json
        expect(response).to have_http_status(:no_content)
      end

      it 'deletes attachment with Password type' do
        password_attachment = @account.attachments.create(
          content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
          description: 'Password attachment',
          account_id: @account.id,
          attachable_type: 'Itam::Password',
          attachable_id: 789
        )
        expect do
          delete :destroy, params: { id: password_attachment.id }, format: :json
        end.to change { @account.attachments.count }.by(-1)
        expect(response).to have_http_status(:no_content)
      end
    end

    context 'when attachment does not exist' do
      it 'returns 404 when attachment ID is invalid' do
        delete :destroy, params: { id: 99999 }, format: :json
        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
