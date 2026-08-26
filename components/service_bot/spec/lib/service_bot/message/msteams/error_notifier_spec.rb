# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Message::Msteams::ErrorNotifier do

  def params
    {message: 'message', user_email: @agent.email, group_id: 123}
  end

  context 'when error comes for v1 account' do
    it 'post message to user' do
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      ServiceBot::Message::Msteams::ErrorNotifier.new(params: params).call
    end
  end

  context 'when event is MESSAGE_RECEIVED and account is v2' do
    it 'sends message to group scope' do
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      ServiceBot::Message::Msteams::ErrorNotifier.new(params: params).call
    end

    it 'sends message to dm scope' do
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      ServiceBot::Message::Msteams::ErrorNotifier.new(params: {message: 'message', user_email: @agent.email}).call
    end
  end
end
