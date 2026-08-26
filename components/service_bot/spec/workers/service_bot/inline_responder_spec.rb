# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::InlineResponder do
  let(:worker) { described_class.new }

  before do
    @user = add_new_user(@account, {active: true})
  end

  before do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
  end

  describe '#perform' do
    context 'when MESSAGE_RECEIVED event occur' do
      let(:args) { {appUser: {profile: {profileUniqueId: @user.email}}, message: {content: {payLoad: {action: 'agent_show_requested_tickets'}}}, event: 'MESSAGE_RECEIVED'} }

      it 'should push proper response to channel using interactive action intent' do
        response = double('response')
        allow(response).to receive(:enrich_message)
        expect_any_instance_of(User).to receive(:make_current).once
        allow_any_instance_of(ServiceBot::ChannelMessage).to receive(:blueprint_view).and_return(:base)
        expect_any_instance_of(ServiceBot::Intents::InteractiveActionIntent).to receive(:build_response).once.and_return(response)
        expect(worker).to receive(:push_response_to_channels).with(
            {channelId: nil, channelType: nil, to: @user.email}.to_json
        )
        worker.perform(args)
      end
    end

    context 'when APP_CONNECTED event occur' do
      let(:args) { {appUser: {profile: {profileUniqueId: @user.email}}, message: {content: {payLoad: {}}}, event: 'APP_CONNECTED'} }

      it 'should push proper response to channel using static action intent' do
        response = double('response')
        allow(response).to receive(:enrich_message)
        expect_any_instance_of(User).to receive(:make_current).once
        allow_any_instance_of(ServiceBot::ChannelMessage).to receive(:blueprint_view).and_return(:base)
        expect_any_instance_of(ServiceBot::Intents::StaticActionsIntent).to receive(:build_response).once.and_return(response)
        expect(worker).to receive(:push_response_to_channels).with(
            {channelId: nil, channelType: nil, to: @user.email}.to_json
        )
        worker.perform(args)
      end
    end

    context 'when event is invalid' do
      let(:args) { {appUser: {profile: {profileUniqueId: @user.email}}, message: {content: {payLoad: {}}}, event: 'BLA_BLA'} }

      it 'should push proper response to channel using unknown intent' do
        response = double('response')
        allow(response).to receive(:enrich_message)
        expect_any_instance_of(User).to receive(:make_current).once
        allow_any_instance_of(ServiceBot::ChannelMessage).to receive(:blueprint_view).and_return(:base)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent).to receive(:call).once.and_return(response)
        worker.perform(args)
      end
    end
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end
end
