# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowMyPendingTickets do

  let(:obj) { described_class }
  before_all do
    Account.current.main_portal_from_cache.make_current
    @requester = add_new_user(@account, { active: true })
  end

  context 'call' do
    it 'post agent show options to channels' do
      @agent.make_current
      allow_any_instance_of(User).to receive(:agent?).and_return(true)
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowAgentOptions).to receive(:call).once
      obj.new(params: { channel_context: { channel_type: 'ms_teams' } }).call
    end

    it 'post show requested tickets to channels' do
      @requester.make_current
      allow_any_instance_of(User).to receive(:agent?).and_return(false)
      expect_any_instance_of(ServiceBot::Msteams::MyTickets).to receive(:call).once
      obj.new(params: { channel_context: { channel_type: 'ms_teams' } }).call
    end
  end
end
