# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Channel::BaseController, type: :unit do
  let(:gchat_config) { described_class::SERVICE_BOT_APPS[:GCHAT] }

  describe 'SERVICE_BOT_APPS[:GCHAT]' do
    it 'has name :service_bot_gchat' do
      expect(gchat_config[:name]).to eq(:service_bot_gchat)
    end

    describe ':skip_msp_check' do
      it 'always returns true regardless of params' do
        expect(gchat_config[:skip_msp_check].call({})).to be true
        expect(gchat_config[:skip_msp_check].call(event: 'MESSAGE_RECEIVED')).to be true
      end
    end

    describe ':skip_user_verification' do
      %w[MESSAGE_DELIVERED MESSAGE_FAILURE WORKSPACE_APP_DISCONNECTED WORKSPACE_APP_CONNECTED WORKSPACE_APP_UPGRADED].each do |event|
        it "returns true for #{event}" do
          expect(gchat_config[:skip_user_verification].call({ event: event })).to be true
        end
      end

      %w[MESSAGE_RECEIVED USER_APP_CONNECTED APP_MENTION].each do |event|
        it "returns false for #{event}" do
          expect(gchat_config[:skip_user_verification].call({ event: event })).to be false
        end
      end
    end

    describe ':sync_email' do
      it 'always returns false' do
        expect(gchat_config[:sync_email].call).to be false
      end
    end

    describe ':set_locale' do
      it 'always returns true' do
        expect(gchat_config[:set_locale].call).to be true
      end
    end

    describe ':events' do
      let(:events) { gchat_config[:events] }

      {
        WORKSPACE_APP_CONNECTED: ServiceBot::Gchat::WorkspaceAppConnected,
        WORKSPACE_APP_UPGRADED: ServiceBot::Gchat::WorkspaceAppConnected,
        MESSAGE_RECEIVED: IntegrationServices::Services::ServiceBot::EventHandlers::Gchat::MessageReceived,
        USER_APP_CONNECTED: IntegrationServices::Services::ServiceBot::EventHandlers::UserAppConnected,
        APP_MENTION: IntegrationServices::Services::ServiceBot::EventHandlers::Gchat::AppMention,
        WORKSPACE_APP_DISCONNECTED: ServiceBot::EventHandlers::WorkspaceAppDisconnected,
        MESSAGE_DELIVERED: ServiceBot::EventHandlers::Gchat::MessageDelivered,
        MESSAGE_FAILURE: ServiceBot::EventHandlers::MessageFailure
      }.each do |event_name, handler_class|
        it "maps #{event_name} to #{handler_class}" do
          expect(events[event_name][:handler]).to eq(handler_class)
        end
      end

      it 'falls back to ServiceBot::Message::Default for unknown events' do
        expect(events[:UNKNOWN_EVENT][:handler]).to eq(ServiceBot::Message::Default)
      end
    end
  end

  describe '#gchat_channel?' do
    let(:controller) { described_class.new }

    it 'returns true when channel_type is GCHAT' do
      allow(controller).to receive(:params).and_return({ channel_type: 'GCHAT' }.with_indifferent_access)
      expect(controller.send(:gchat_channel?)).to be true
    end

    it 'returns false when channel_type is SLACK' do
      allow(controller).to receive(:params).and_return({ channel_type: 'SLACK' }.with_indifferent_access)
      expect(controller.send(:gchat_channel?)).to be false
    end

    it 'returns false when channel_type is MS_TEAMS' do
      allow(controller).to receive(:params).and_return({ channel_type: 'MS_TEAMS' }.with_indifferent_access)
      expect(controller.send(:gchat_channel?)).to be false
    end

    it 'returns false when channel_type is nil' do
      allow(controller).to receive(:params).and_return({ channel_type: nil }.with_indifferent_access)
      expect(controller.send(:gchat_channel?)).to be false
    end
  end

  describe '#skip_user_verification?' do
    let(:controller) { described_class.new }

    before do
      allow(controller).to receive(:params).and_return(params.with_indifferent_access)
    end

    context 'for GCHAT channel' do
      let(:params) { { channel_type: 'GCHAT', event: 'WORKSPACE_APP_CONNECTED' } }

      it 'returns true for WORKSPACE_APP_CONNECTED' do
        expect(controller.send(:skip_user_verification?)).to be true
      end
    end

    context 'for GCHAT MESSAGE_RECEIVED' do
      let(:params) { { channel_type: 'GCHAT', event: 'MESSAGE_RECEIVED' } }

      it 'returns false' do
        expect(controller.send(:skip_user_verification?)).to be false
      end
    end
  end

  describe '#event' do
    let(:controller) { described_class.new }

    before do
      allow(controller).to receive(:params).and_return(params.with_indifferent_access)
    end

    context 'for known GCHAT event' do
      let(:params) { { channel_type: 'GCHAT', event: 'MESSAGE_RECEIVED' } }

      it 'returns the handler config for the event' do
        expect(controller.send(:event)[:handler]).to eq(IntegrationServices::Services::ServiceBot::EventHandlers::Gchat::MessageReceived)
      end
    end

    context 'for unknown GCHAT event' do
      let(:params) { { channel_type: 'GCHAT', event: 'SOME_UNKNOWN_EVENT' } }

      it 'falls back to the default handler' do
        expect(controller.send(:event)[:handler]).to eq(ServiceBot::Message::Default)
      end
    end
  end
end
