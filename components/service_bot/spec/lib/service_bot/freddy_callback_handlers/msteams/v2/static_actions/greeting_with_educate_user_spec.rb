# frozen_string_literal: true

require 'spec_helper'
require_relative '../../static_actions_intent_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::GreetingWithEducateUser do
  include StaticActionsIntentPayloadHelper

  let(:greeting_with_educate_user) { described_class }

  before do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end

  context 'when action is greeting_with_educate_user' do
    it 'calls v2 dm static actions handler' do
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::GreetingWithEducateUser::Dm).to receive(:call).once
      greeting_with_educate_user.new(params: payload(action: 'greeting_with_educate_user')).call
    end

    it 'calls v2 group static actions handler' do
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::GreetingWithEducateUser::Group).to receive(:call).once
      greeting_with_educate_user.new(params: payload(action: 'greeting_with_educate_user', scope: 'GROUP')).call
    end
  end
end
