# frozen_string_literal: true
require 'spec_helper'
module ServiceBot
  module Channel
    RSpec.describe ServiceBotController, type: :controller, v2_controller: true do
      routes { ServiceBot::Engine.routes }
      include ::ServiceBot::AuthHelper
      before do
        setup
        stub_private_api
        create_service_bot_slack_application
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      def request_params
        { version: '_', format: :json }
      end

      def create_service_bot_slack_application
        return if Integrations::Application.find_by(name: 'service_bot_slack')
        Integrations::Application.create(name: 'service_bot_slack', display_name: 'integrations.servicebot.slack.label', description: 'integrations.servicebot.slack.description', listing_order: 53, options: ({ direct_install: true, auth_url: '/integrations/service_bot/slack/oauth', edit_url: '/integrations/service_bot/slack/edit' }), application_type: 'slack')
      end

      def clear_slack_application
        Integrations::Application.find_by(name: 'service_bot_slack').destroy
      end

      it 'destroy service bot application' do
        allow(::Integrations::InstalledApplication).to receive(:native_app?).and_return(false).at_most(:once)
        delete(:destroy, construct_params(application: 'slack'))
        assert_response(:no_content)

      end
      it 'destroy unknown application' do
        allow(::Integrations::InstalledApplication).to receive(:native_app?).and_return(false).at_most(:once)
        delete(:destroy, construct_params(application: 'unknown-application'))
        assert_response(:no_content)
      end

      describe '#destroy' do
        it 'returns no content' do
          clear_slack_application
          allow(create_service_bot_slack_application).to receive(:destroy)
          delete :destroy, params: { application: 'slack' }
          expect(response).to have_http_status(:no_content)
        end
      end
    end
  end
end
