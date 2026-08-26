# frozen_string_literal: true

require 'spec_helper'
require_relative 'smalltalk_intent_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent do
  include SmalltalkIntentPayloadHelper

  context 'when scope is dm' do
    it 'should call small talk dm handler' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent::Dm).to receive(:call).once
      ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent.new(params: payload(scope: 'DM')).call
    end
  end

  context 'when scope is group' do
    it 'should call small talk group handler' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent::Group).to receive(:call).once
      ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent.new(params: payload(scope: 'GROUP')).call
    end
  end
end
