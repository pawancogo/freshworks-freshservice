# frozen_string_literal: true

require 'spec_helper'

RSpec.describe EmailTemplatesController, type: :controller, v2_controller: true do
  include EmailNotificationTemplateHelper
  include SolutionsHelper

  before { setup }

  before(:each) do
    stub_private_api
  end

  describe '#show' do

    let(:custom_role) { create_role({ name: "custom_role_#{Time.now.to_i}", privilege_list: @agent.abilities } ) }

    let(:user) { add_agent(@account, { role_ids: ["#{custom_role.id}"], privileges: custom_role.privileges }) }

    before do
      @account.make_current
      @current_user = user
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@current_user.single_access_token, 'X')
    end

    it 'should not return email notification template when notification type is valid' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      get :show, params: { workspace_id: Workspace.primary_workspace_display_id, id: Time.now.to_i, agent_notification: true}, format: :json
      expect(response).to have_http_status(:not_found)
    end

    it 'should return email notification dynamic template - when dynamic template available in provided language' do
      template = Workspace.primary_workspace.email_notifications.find_by(notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVAL)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      dynamic_template = create_dynamic_notification_template({ language: :de, email_notification_id: template.id })
      get :show, params: { workspace_id: Workspace.primary_workspace.display_id, id: template.notification_type, agent_notification: true, language: :de}, format: :json
      expect(response).to have_http_status(:success)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response.dig('email_template', 'body')).to(eq(dynamic_template.description))
      expect(parsed_response.dig('email_template', 'subject')).to(eq(dynamic_template.subject))
    ensure
      dynamic_template.destroy
    end

    it 'should return agent email notification default template - when language param is not given' do
      template = Workspace.primary_workspace.email_notifications.find_by(notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVAL)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      get :show, params: { workspace_id: Workspace.primary_workspace.display_id, id: template.notification_type, agent_notification: true}, format: :json
      expect(response).to have_http_status(:success)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response.dig('email_template', 'body')).to(eq(template.agent_template))
      expect(parsed_response.dig('email_template', 'subject')).to(eq(template.agent_subject_template))
    end

    it 'should return agent email notification default template - when dynamic template unavailable in requested language' do
      template = Workspace.primary_workspace.email_notifications.find_by(notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVAL)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      get :show, params: { workspace_id: Workspace.primary_workspace.display_id, id: template.notification_type, agent_notification: true, language: :cs, default_lang_fallback: true}, format: :json
      expect(response).to have_http_status(:success)
    end

    it 'should not return agent email notification default template - when dynamic template unavailable in requested language' do
      template = Workspace.primary_workspace.email_notifications.find_by(notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVAL)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      get :show, params: { workspace_id: Workspace.primary_workspace.display_id, id: template.notification_type, agent_notification: true, language: :cs}, format: :json
      expect(response).to have_http_status(:not_found)
    end

    it 'should return agent email notification default template - when dynamic_content feature is disabled' do
      template = Workspace.primary_workspace.email_notifications.find_by(notification_type: Itil::EmailNotification::SERVICE_REQUEST_APPROVAL)
      allow_any_instance_of(Account).to receive(:features_included?).with(:dynamic_content).and_return(false)
      get :show, params: { workspace_id: Workspace.primary_workspace.display_id, id: template.notification_type, agent_notification: true, language: :de}, format: :json
      expect(response).to have_http_status(:not_found)
    end

    describe 'global workspace with journey notification' do
      let(:journey_template_id) { Itil::EmailNotificationConstants::JRN_INITIATED }

      before do
        allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
        Account.current.features.journeys.create unless Account.current.features_included?(:journeys)
        global_ws = @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        if global_ws
          Itil::EmailNotification.find_or_create_by!(
            account_id: @account.id,
            workspace_id: global_ws.display_id,
            notification_type: journey_template_id
          ) do |n|
            if n.new_record?
              n.requester_notification = true
              n.agent_notification = false
              n.requester_subject_template = 'Subject'
              n.requester_template = 'Body'
              n.agent_subject_template = ''
              n.agent_template = ''
            end
          end
        end
      end

      context 'when user has view_journeys in any workspace' do
        let(:role_with_journey) { create_role(name: "role_view_journeys_#{Time.now.to_i}", privilege_list: %w[view_journeys]) }
        let(:user_with_journey) { add_agent(@account, { role_ids: ["#{role_with_journey.id}"], privileges: role_with_journey.privileges }) }

        before do
          @current_user = user_with_journey
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@current_user.single_access_token, 'X')
        end

        it 'returns success and allows access' do
          get :show, params: {
            workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
            id: journey_template_id,
            agent_notification: true
          }, format: :json
          expect(response).to have_http_status(:success)
          parsed = JSON.parse(response.body)
          expect(parsed).to have_key('email_template')
        end
      end

      context 'when user does not have view_journeys' do
        let(:role_no_journey) { create_role(name: "role_no_journey_#{Time.now.to_i}", privilege_list: %w[view_contacts]) }
        let(:user_no_journey) { add_agent(@account, { role_ids: ["#{role_no_journey.id}"], privileges: role_no_journey.privileges }) }

        before do
          @current_user = user_no_journey
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@current_user.single_access_token, 'X')
        end

        it 'returns 403 forbidden' do
          get :show, params: {
            workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
            id: journey_template_id,
            agent_notification: true
          }, format: :json
          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end
end
