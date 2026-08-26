# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/answer_bot_helper.rb')

RSpec.describe ServiceBot::Channel::A3::IntentsController, type: :controller do
  routes { ServiceBot::Engine.routes }
  include AnswerBotHelper

  before do
    setup
    stub_private_api
    @portal = @account.main_portal_from_cache.make_current
    @user = add_new_user(@account, { active: true })
  end

  def slack_a3_payload(event_type: 'message_received')
    {
      intent: 'MESSAGE',
      product_user_id: @user.id,
      product_ticket_id: '42',
      intent_params: {
        messages: [{ message_content: { content: 'Hi' }, message_source_type: 'UNKNOWN' }]
      },
      metadata: {
        channel_context: {
          channel_type: 'SLACK',
          event_type: event_type,
          account_id: @account.id,
          scope: 'GROUP',
          conversation_id: 'cc-1'
        }
      }
    }.with_indifferent_access
  end

  describe 'POST #create' do
    context 'when channel is SLACK and event is message_received' do
      before do
        allow_any_instance_of(ServiceBot::A3CallbackHandlers::Slack::MessageReceived).to receive(:call)
        allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:handle_message_delay)
        allow(VirtualAgent::Metrics).to receive(:new).and_return(instance_double(VirtualAgent::Metrics, call: true))
      end

      it 'returns 202 Accepted' do
        freddy_to_freshservice(slack_a3_payload)
        expect(response).to have_http_status(:accepted)
      end

      it 'handles message delay before delegating' do
        expect_any_instance_of(ServiceBot::LoadingEvent).to receive(:handle_message_delay)
        freddy_to_freshservice(slack_a3_payload)
      end

      it 'delegates to Slack::MessageReceived' do
        expect_any_instance_of(ServiceBot::A3CallbackHandlers::Slack::MessageReceived).to receive(:call)
        freddy_to_freshservice(slack_a3_payload)
      end
    end

    context 'when channel is SLACK and event is app_mention' do
      before do
        allow_any_instance_of(ServiceBot::A3CallbackHandlers::Slack::AppMention).to receive(:call)
        allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:handle_message_delay)
        allow(VirtualAgent::Metrics).to receive(:new).and_return(instance_double(VirtualAgent::Metrics, call: true))
      end

      it 'delegates to Slack::AppMention' do
        expect_any_instance_of(ServiceBot::A3CallbackHandlers::Slack::AppMention).to receive(:call)
        freddy_to_freshservice(slack_a3_payload(event_type: 'app_mention'))
        expect(response).to have_http_status(:accepted)
      end
    end

    context 'when channel is MS_TEAMS and channel_context includes channel_type (A3 callback)' do
      before do
        allow_any_instance_of(ServiceBot::A3CallbackHandlers::Msteams::MessageReceived).to receive(:call)
        allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:handle_message_delay)
        allow(VirtualAgent::Metrics).to receive(:new).and_return(instance_double(VirtualAgent::Metrics, call: true))
      end

      it 'returns 202 and delegates to Msteams::MessageReceived' do
        expect_any_instance_of(ServiceBot::A3CallbackHandlers::Msteams::MessageReceived).to receive(:call)
        payload = {
          intent: 'MESSAGE',
          product_user_id: @user.id,
          product_ticket_id: '1777582602020',
          intent_params: {
            messages: [{ type: 'text', message_content: { content: 'Thanks!' } }]
          },
          metadata: {
            channel_context: {
              channel_type: 'MS_TEAMS',
              scope: 'DM',
              event_type: 'message_received',
              account_id: @account.id,
              user_id: @user.id,
              portal_id: @portal.id,
              user_email: @user.email,
              timezone: '+00:00',
              request_id: SecureRandom.uuid,
              account_domain: @account.full_domain,
              fs_request_id: SecureRandom.uuid
            }
          }
        }.with_indifferent_access
        freddy_to_freshservice(payload)
        expect(response).to have_http_status(:accepted)
      end
    end

    context 'when channel is support_portal' do
      before do
        allow_any_instance_of(ServiceBot::A3CallbackHandlers::Portal::MessageReceived).to receive(:call)
        allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:handle_message_delay)
        allow(VirtualAgent::Metrics).to receive(:new).and_return(instance_double(VirtualAgent::Metrics, call: true))
      end

      it 'returns 202 and applies locale for portal channel' do
        expect_any_instance_of(ServiceBot::Channel::A3::IntentsController).to receive(:set_locale).and_call_original
        payload = {
          intent: 'MESSAGE',
          product_user_id: @user.id,
          metadata: {
            channel_context: {
              channel_type: 'support_portal',
              event_type: 'message_received',
              account_id: @account.id
            }
          }
        }.with_indifferent_access
        freddy_to_freshservice(payload)
        expect(response).to have_http_status(:accepted)
      end
    end

    context 'authentication' do
      before do
        allow_any_instance_of(ServiceBot::A3CallbackHandlers::Slack::MessageReceived).to receive(:call)
        allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:handle_message_delay)
        allow(VirtualAgent::Metrics).to receive(:new).and_return(instance_double(VirtualAgent::Metrics, call: true))
      end

      it 'returns unauthorized when JWT is invalid' do
        invalid_freddy_header
        post :create, params: slack_a3_payload
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end
end
