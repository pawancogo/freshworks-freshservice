# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::GreetingWithEducateUser::Group do

  let(:greeting_with_educate_user) { described_class }

  before do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end

  context 'when action is greeting_with_educate_user' do
    it 'calls post template in channel' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      greeting_with_educate_user.new(params: { channel_context: { channel_type: 'ms_teams' } }).call
    end
  end
end
