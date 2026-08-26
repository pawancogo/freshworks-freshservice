# frozen_string_literal: true

require 'spec_helper'
require_relative '../../static_actions_intent_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket do
  include StaticActionsIntentPayloadHelper

  let(:show_specific_ticket) { described_class }
  before { @agent.make_current }
  before_all do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end

  context 'when ticket is searched in group' do
    it 'calls v2 group static actions handler' do
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket::Group).to receive(:call).once
      show_specific_ticket.new(params: payload(action: 'show_specific_ticket', scope: 'GROUP')).call
    end
  end

  context 'when ticket is searched in dm' do
    it 'calls v2 dm static actions handler' do
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket::Dm).to receive(:call).once
      show_specific_ticket.new(params: payload(action: 'show_specific_ticket')).call
    end
  end
end
