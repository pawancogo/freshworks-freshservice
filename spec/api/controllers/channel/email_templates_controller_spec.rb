# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Channel::EmailTemplatesController, type: :controller, v2_controller: true do
  include EmailNotificationTemplateHelper

  before { setup }

  describe '#show' do
    let(:test_notification_type) { Faker::Number.number(digits: 3) }
    let(:notification_template) { create_email_notification(notification_type: test_notification_type) }

    context 'common invalid scenarios' do
      it 'renders not found when email template ID is invalid' do
        get :show, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: Faker::Number.number(digits: 8), agent_notification: false, language: 'en' }
        expect(response).to have_http_status(:not_found)
      end

      it 'renders error when agent_notification param is invalid' do
        get :show, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: Faker::Number.number(digits: 8), agent_notification: 'not_a_boolean', language: 'en' }
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['errors'][0]).to eq({'field' => 'agent_notification', 'message' => 'It should be of type Boolean', 'code' => 'datatype_mismatch'})
      end

      it 'renders error when language param is invalid' do
        get :show, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: Faker::Number.number(digits: 8), agent_notification: false, language: 'invalid_language' }
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['errors'][0]).to eq({'field' => 'language', 'message' => "It should be one of these values: '#{DynamicNotificationTemplate::LANGUAGE_MAP.keys.join(',')}'", 'code' => 'invalid_value'})
      end

      it 'renders not found when dynamic template not found when language is not the default locale' do
        get :show, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, id: notification_template.notification_type, agent_notification: false, language: 'fr' }
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'with ESM feature' do

      let!(:workspace) { @account.workspaces.create({ name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr], primary: false }) }
      let(:notification_template) { create_ws_email_notification(notification_type: test_notification_type) }

      # Align Workspace.current with params[:workspace_id] so template setup hits the same rows EmailTemplatesController loads via current_context.
      before { workspace.make_current }

      it 'returns agent email notification template' do
        get :show, params: { workspace_id: workspace.display_id, id: notification_template.notification_type, agent_notification: true, language: 'en' }, format: :json
        expect(response).to have_http_status(:success)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['email_template']['id']).to eq(notification_template.notification_type)
        expect(parsed_response['email_template']['subject']).to eq(notification_template.agent_subject_template)
        expect(parsed_response['email_template']['body']).to eq(notification_template.agent_template)
      end

      it 'returns requester email notification template' do
        get :show, params: { workspace_id: workspace.display_id, id: notification_template.notification_type, agent_notification: false, language: 'en' }, format: :json
        expect(response).to have_http_status(:success)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['email_template']['id']).to eq(notification_template.notification_type)
        expect(parsed_response['email_template']['subject']).to eq(notification_template.requester_subject_template)
        expect(parsed_response['email_template']['body']).to eq(notification_template.requester_template)
      end

      it 'returns the disabled requester email notification template' do
        notification_template = create_ws_email_notification(notification_type: test_notification_type, requester_notification: false)
        get :show, params: { workspace_id: workspace.display_id, id: notification_template.notification_type, agent_notification: false, language: 'en' }, format: :json
        expect(response).to have_http_status(:success)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['email_template']['id']).to eq(notification_template.notification_type)
        expect(parsed_response['email_template']['subject']).to eq(notification_template.requester_subject_template)
        expect(parsed_response['email_template']['body']).to eq(notification_template.requester_template)
        expect(parsed_response['email_template']['enabled']).to be_falsey
      end

      it 'returns requester email notification template when params are not given' do
        get :show, params: { workspace_id: workspace.display_id, id: notification_template.notification_type }, format: :json
        expect(response).to have_http_status(:success)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['email_template']['id']).to eq(notification_template.notification_type)
        expect(parsed_response['email_template']['subject']).to eq(notification_template.requester_subject_template)
        expect(parsed_response['email_template']['body']).to eq(notification_template.requester_template)
      end

      it 'returns agent dynamic email notification template' do
        dynamic_notification_template = create_dynamic_notification_template({ email_notification_id: notification_template.id, language: :fr })
        get :show, params: { workspace_id: workspace.display_id, id: notification_template.notification_type, agent_notification: true, language: 'fr' }, format: :json
        expect(response).to have_http_status(:success)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['email_template']['id']).to eq(notification_template.notification_type)
        expect(parsed_response['email_template']['subject']).to eq(dynamic_notification_template.subject)
        expect(parsed_response['email_template']['body']).to eq(dynamic_notification_template.description)
      end

      it 'returns requester dynamic email notification template' do
        dynamic_notification_template = create_dynamic_notification_template({ email_notification_id: notification_template.id, category: DynamicNotificationTemplate::CATEGORIES[:requester], language: :fr })
        get :show, params: { workspace_id: workspace.display_id, id: notification_template.notification_type, agent_notification: false, language: 'fr' }, format: :json
        expect(response).to have_http_status(:success)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['email_template']['id']).to eq(notification_template.notification_type)
        expect(parsed_response['email_template']['subject']).to eq(dynamic_notification_template.subject)
        expect(parsed_response['email_template']['body']).to eq(dynamic_notification_template.description)
      end
    end
  end
end
