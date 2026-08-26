# frozen_string_literal: true

require 'spec_helper'
require_relative 'static_actions_intent_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::StaticActionsIntent do
  include StaticActionsIntentPayloadHelper
  let(:obj) { described_class }
  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  context 'when account is v2' do
    context 'when action is show_specific_ticket' do
      it 'calls v2 static actions handler' do
        allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
        allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::V2StaticActionsIntentHandler).to receive(:call).once
        @agent.make_current
        obj.new(params: payload(action: 'show_specific_ticket')).call
      end
    end

    context 'when action is greeting_with_educate_user' do
      it 'calls v1 static actions handler' do
        allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::V1StaticActionsIntentHandler).to receive(:call).once
        @agent.make_current
        obj.new(params: payload(action: 'greeting_with_educate_user')).call
      end
    end
  end

  context 'when account is v1' do
    context 'when action is show_specific_ticket' do
      it 'calls v1 static actions handler' do
        allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(false)
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::V1StaticActionsIntentHandler).to receive(:call).once
        @agent.make_current
        obj.new(params: payload(action: 'show_specific_ticket')).call
      end
    end

    context 'when action is educate_user' do
      it 'calls v1 static actions handler' do
        allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(false)
        allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::V1StaticActionsIntentHandler).to receive(:call).once
        @agent.make_current
        obj.new(params: payload(action: 'educate_user')).call
      end
    end
  end
end
