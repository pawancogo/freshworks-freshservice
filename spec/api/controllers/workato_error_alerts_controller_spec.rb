# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkatoErrorAlertsController, type: :controller do
  before do
    setup
  end

  let(:valid_auth_token) { Workato::WORKATO_CONFIG[:email_token] }
  let(:valid_params) { { 'html' => '<div>Error details</div>' } }
  let(:email_args) { { account_id: @account.id, folder_name: 'test_folder', recipe_name: 'Test Recipe', recipe_id: 12, error_message: 'Test Error Message', job_id: 123 } }
  let(:email_info) { { send_error_alert: true, users: ['test@example.com'] } }

  describe 'POST #notify_error' do
    it 'should return access_denied if its invalid auth token' do
      request.headers['Authorization'] = 'invalid_token'
      post :notify_error, params: valid_params, format: :json
      expect(JSON.parse(response.body)['code']).to eql('access_denied')
    end

    it 'returns true for multipart form content type' do
      request.content_type = 'multipart/form-data'
      expect(controller.send(:valid_content_type?)).to be true
    end

    it 'should not send mail with valid params but invalid account id' do
      email_args[:account_id] = 99999
      email_args[:folder_name] = nil
      allow(ErrorAlerts::WorkatoErrorParser).to receive_message_chain(:new, :parse).and_return(email_args)
      request.headers['Authorization'] = valid_auth_token
      expect(WorkatoErrorAlertMailer).not_to receive(:send_error_alert)
      post :notify_error, params: valid_params, format: :json
      expect(response).to have_http_status(:no_content)
    end

    it 'should send mail with valid auth token and account id and if send_error_alert is true ' do
      allow(ErrorAlerts::WorkatoErrorParser).to receive_message_chain(:new, :parse).and_return(email_args)
      allow(DevopsPlatform::FetchAlertConfigService).to receive(:call).with(app_name: email_args[:folder_name]).and_return(email_info)
      mail_double = instance_double(ActionMailer::MessageDelivery)
      allow(mail_double).to receive(:deliver_custom)
      allow(WorkatoErrorAlertMailer).to receive(:send_error_alert).with(hash_including(email_args)).and_return(mail_double)
      request.headers['Authorization'] = valid_auth_token
      expect(WorkatoErrorAlertMailer).to receive(:send_error_alert).with(hash_including(email_args)).once
      post :notify_error, params: valid_params, format: :json
      expect(response).to have_http_status(:no_content)
    end

    it 'does not send alert when send_error_alert is false' do
      email_info[:send_error_alert] = false
      allow(ErrorAlerts::WorkatoErrorParser).to receive_message_chain(:new, :parse).and_return(email_args)
      allow(DevopsPlatform::FetchAlertConfigService).to receive(:call).with(app_name: email_args[:folder_name]).and_return(email_info)
      request.headers['Authorization'] = valid_auth_token
      expect(WorkatoErrorAlertMailer).not_to receive(:send_error_alert)
      post :notify_error, params: valid_params, format: :json
      expect(response).to have_http_status(:no_content)
    end

    it 'does not send alert when users list is empty' do
      email_info[:users] = []
      allow(ErrorAlerts::WorkatoErrorParser).to receive_message_chain(:new, :parse).and_return(email_args)
      allow(DevopsPlatform::FetchAlertConfigService).to receive(:call).with(app_name: email_args[:folder_name]).and_return(email_info)
      request.headers['Authorization'] = valid_auth_token
      expect(WorkatoErrorAlertMailer).not_to receive(:send_error_alert)
      post :notify_error, params: valid_params, format: :json
      expect(response).to have_http_status(:no_content)
    end

    it 'does not fetches alert config when folder name is present' do
      email_args.delete(:folder_name)
      controller.send(:fetch_alert_config, email_args)
      expect(email_args[:email_info]).to be_nil
    end

    it 'returns false for non-multipart form content type' do
      allow(request).to receive_message_chain(:content_mime_type, :ref).and_return(:invalid_form)
      post :notify_error, params: valid_params, format: :json
      expect(response).to have_http_status(:forbidden)
    end
  end
end
