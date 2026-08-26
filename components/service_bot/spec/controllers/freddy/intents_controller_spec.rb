# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/answer_bot_helper.rb')

describe Freddy::IntentsController do
  include AnswerBotHelper
  include SolutionsHelper

  before_all do
    @portal = @account.main_portal_from_cache.make_current
    @user = add_new_user(@account, { active: true })
    @user_id = @user.id
  end

  def installed_application
    @_installed_application ||= begin
                                  return service_bot_installed if service_bot_installed
                                  Account.current.installed_applications.create(application: application,
                                                                                configs: {
                                                                                  'inputs' => { 'channel_id' => 1234 },
                                                                                  'notifications' => { 'ticket_status_change' => true, 'ticket_reply' => true,
                                                                                                       'sr_approval' => true, 'change_approval' => true },
                                                                                  'virtual_agent' => true
                                                                                })
                                end
  end

  def service_bot_installed
    Integrations::InstalledApplication.find_by(application_id: application.id)
  end

  def application
    @_application ||= begin
                        return slack_application if slack_application
                        Integrations::Application.create(
                          name: 'service_bot_slack',
                          display_name: 'integrations.servicebot.slack.label',
                          description: 'integrations.servicebot.slack.description',
                          listing_order: 53,
                          options: { direct_install: true,
                                     auth_url: '/integrations/service_bot/slack/oauth',
                                     edit_url: '/integrations/service_bot/slack/edit' },
                          application_type: 'slack'
                        )
                      end
  end

  def slack_application
    Integrations::Application.find_by(name: 'service_bot_slack')
  end

  describe 'create' do
    context 'when channel_type is SLACK' do
      context '#Message Received Event' do
        before(:each) do
          allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived).to receive(:call).and_return({})
          allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::AppMention).to receive(:call).and_return({})
          allow_any_instance_of(Integrations::InstalledApplication).to receive(:native_app?).and_return(false)
          expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::MessageReceived).to receive(:call).once
        end

        context 'when freddy responds with intent_type: service_item' do
          it 'should process service items intent' do
            payload = service_items_advice_payload(@account, @portal, @user_id, :slack)
            freddy_to_freshservice(payload)
            expect(response.status).to eq(202)
          end
        end

        context 'when va summarization is enabled and freddy responds with intent_type: service_item' do
          it 'handles delay' do
            allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
            allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
            expect_any_instance_of(ServiceBot::LoadingEvent).to receive(:handle_message_delay).once
            payload = service_items_advice_payload(@account, @portal, @user_id, :slack)
            freddy_to_freshservice(payload)
            expect(response.status).to eq(202)
          end
        end

        context 'when freddy responds with intent_type: solution_articles' do
          it 'should process solution_articles intent' do
            payload = solution_articles_advice_payload(@account, @portal, @user_id, :slack)
            freddy_to_freshservice(payload)
            expect(response.status).to eq(202)
          end
        end

        context 'when freddy responds with intent_type: static_actions' do
          it 'should process static_actions intent' do
            payload = static_actions_advice_payload(@account, @portal, @user_id, :slack)
            freddy_to_freshservice(payload)
            expect(response.status).to eq(202)
          end
        end

        context 'when freddy responds with intent_type: smalltalk' do
          it 'should process smalltalk intent' do
            payload = smalltalk_advice_payload(@account, @portal, @user_id, :slack)
            freddy_to_freshservice(payload)
            expect(response.status).to eq(202)
          end
        end

        context 'when freddy responds with intent_type: unknown' do
          it 'should process unknown intent' do
            payload = unknown_advice_payload(@account, @portal, @user_id, :slack)
            freddy_to_freshservice(payload)
            expect(response.status).to eq(202)
          end
        end

        context 'when freddy responds with intent_type: hybrid' do
          it 'should process hybrid intent' do
            payload = hybrid_advice_payload(@account, @portal, @user_id, :slack, :message_received)
            freddy_to_freshservice(payload)
            expect(response.status).to eq(202)
          end
        end
      end

      context '#App Mention event' do
        context 'when freddy responds with intent_type: hybrid' do
          it 'should process hybrid intent' do
            expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::AppMention).to receive(:call).once
            payload = hybrid_advice_payload(@account, @portal, @user_id, :slack, :app_mention)
            freddy_to_freshservice(payload)
            expect(response.status).to eq(202)
          end
        end
      end

      it 'sets the locale' do
        expect_any_instance_of(Helpdesk::Utils::LocaleMethods).to receive(:set_locale).once
        payload = static_actions_advice_payload(@account, @portal, @user_id, :slack, :app_mention)
        freddy_to_freshservice(payload)
        expect(response.status).to eq(202)
      end
    end

    context 'when channel_type is MsTeams' do
      before(:each) do
        allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived).to receive(:call).once
      end

      context '#Message Received Event' do
        it 'process static action intent' do
          payload = static_actions_advice_payload(@account, @portal, @user_id)
          freddy_intent_request(payload)
          expect(response.status).to eq(202)
        end

        it 'process service items intent' do
          payload = service_items_advice_payload(@account, @portal, @user_id)
          freddy_intent_request(payload)
          expect(response.status).to eq(202)
        end

        it 'process solution articles intent' do
          payload = solution_articles_advice_payload(@account, @portal, @user_id)
          freddy_intent_request(payload)
          expect(response.status).to eq(202)
        end

        it 'process small talk intent' do
          payload = smalltalk_advice_payload(@account, @portal, @user_id)
          freddy_intent_request(payload)
          expect(response.status).to eq(202)
        end

        it 'process hybrid intent' do
          payload = hybrid_advice_payload(@account, @portal, @user_id)
          freddy_intent_request(payload)
          expect(response.status).to eq(202)
        end
      end

      context 'when installed version is V1' do
        it 'does not set the locale' do
          expect_any_instance_of(Helpdesk::Utils::LocaleMethods).to receive(:set_locale).never
          allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(false)
          payload = smalltalk_advice_payload(@account, @portal, @user_id)
          freddy_to_freshservice(payload)
          expect(response.status).to eq(202)
        end
      end

      context 'when installed version is higher than V1' do
        it 'sets the locale' do
          expect_any_instance_of(Helpdesk::Utils::LocaleMethods).to receive(:set_locale).once
          allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
          payload = smalltalk_advice_payload(@account, @portal, @user_id)
          freddy_to_freshservice(payload)
          expect(response.status).to eq(202)
        end
      end
    end
  end

  describe 'authentication' do
    it 'checks for valid jwt token' do
      payload = static_actions_advice_payload(@account, @portal, @user_id, :ms_teams)
      invalid_freddy_header
      post :create, params: payload
      expect(response.status).to eq(401)
    end

    it 'check for valid Account' do
      payload = static_actions_advice_payload(@account, @portal, @user_id, :ms_teams)
      request.host = "#{Time.now.to_i}#{Faker::Internet.domain_name}"
      freddy_intent_request(payload)
      expect(response.status).to eq(404)
      response.body.include?('Maybe this is still fresh!').should be_eql(true)
      response.body.include?("We couldn't find").should be_eql(true)
    end

    it 'check valid user' do
      payload = static_actions_advice_payload(@account, @portal, @user_id, :ms_teams)
      payload[:channel_context][:user_email] = Faker::Internet.email
      freddy_to_freshservice(payload)
      expect(response.status).to eq(404)
      expect(response.body).to eq({"error":'user_not_found'}.to_json)
    end

    it 'check valid portal' do
      payload = static_actions_advice_payload(@account, nil, @user_id, :ms_teams)
      payload[:channel_context][:user_email] = @user.email
      freddy_to_freshservice(payload)
      expect(response.status).to eq(202)
    end
  end

  describe '#gen_ai_intent?' do
    let(:params) { { channel_context: { channel_type: 'SLACK', event_type: 'app_mention' }, responses: [{ intent_type: 'smalltalk' }] }.with_indifferent_access }
    before do
      allow(controller).to receive(:params).and_return(params)
    end

    context 'when v3 flag is enabled' do
      it 'includes smalltalk and static_actions in GEN_AI_INTENT_TYPES' do
        allow(Account.current).to receive(:virtual_agent_v3?).and_return(true)
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        allow(Account.current).to receive(:conversational_support_in_slack_channel?).and_return(true)
        expect(controller.send(:gen_ai_intent?)).to be true
      end
    end

    context 'when v3 flag is disabled' do
      it 'does not include smalltalk and static_actions in GEN_AI_INTENT_TYPES' do
        allow(Account.current).to receive(:virtual_agent_v3?).and_return(false)
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        allow(Account.current).to receive(:conversational_support_in_slack_channel?).and_return(true)
        expect(controller.send(:gen_ai_intent?)).to be false
      end
    end
  end

  describe '#set_locale?' do
    before do
      allow(controller).to receive(:params).and_return(params)
    end

    context 'when channel_type is SLACK' do
      let(:params) { { channel_context: { channel_type: 'SLACK' } }.with_indifferent_access }

      it 'returns true' do
        expect(controller.send(:set_locale?)).to be true
      end
    end

    context 'when channel_type is GCHAT' do
      let(:params) { { channel_context: { channel_type: 'GCHAT' } }.with_indifferent_access }

      it 'returns true (independent of msteams_v2_account?)' do
        expect(controller.send(:set_locale?)).to be true
      end
    end

    context 'when channel_type is MS_TEAMS' do
      let(:params) { { channel_context: { channel_type: 'MS_TEAMS' } }.with_indifferent_access }

      it 'returns true only when the account is msteams_v2' do
        allow(Account.current).to receive(:msteams_v2_account?).and_return(true)
        expect(controller.send(:set_locale?)).to be true
      end

      it 'returns false when the account is not msteams_v2' do
        allow(Account.current).to receive(:msteams_v2_account?).and_return(false)
        expect(controller.send(:set_locale?)).to be false
      end
    end
  end
end
