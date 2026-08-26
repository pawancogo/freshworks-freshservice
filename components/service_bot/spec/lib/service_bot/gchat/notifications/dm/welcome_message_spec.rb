# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::Notifications::Dm::WelcomeMessage, type: :unit do
  before do
    @account.main_portal_from_cache.make_current
    @requester = add_new_user(@account, { active: true })
    @requester.make_current
  end

  let(:params) { { some_option: true } }
  let(:service) { described_class.new(params: params) }

  describe '#initialize' do
    it 'stores the params' do
      expect(service.instance_variable_get(:@params)).to eq(params)
    end
  end

  describe '#call' do
    it 'sends welcome payload with GCHAT cards' do
      captured = nil
      allow(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
        captured = args[:payload]
        double(call: true)
      end

      service.call

      expect(captured.dig(:body, 'GCHAT', 'cards')).to be_present
      expect(captured[:realm]).to eq('gchat')
      expect(captured[:user_email]).to eq(@requester.email)
    end

    it 'returns the result of PostMessage#call' do
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: :sent))
      expect(service.call).to eq(:sent)
    end
  end

  describe '#welcome_payload (private)' do
    it 'uses :gchat_welcome_message template' do
      factory_double = double(dm_payload: { body: {} })
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        hash_including(template: :gchat_welcome_message)
      ).and_return(factory_double)

      service.send(:welcome_payload)
    end
  end

  describe '#template_params (private)' do
    it 'returns message with user name from I18n' do
      tp = service.send(:template_params)
      expected_message = I18n.t('answer_bot.educate_user', user_name: @requester.name)
      expect(tp[:message]).to eq(expected_message)
    end

    it 'merges the educate-user button payload keys so the welcome card can render the two buttons' do
      tp = service.send(:template_params)
      expect(tp).to have_key(:gchat_my_open_tickets_action_parameter_value)
      expect(tp).to have_key(:gchat_my_approvals_action_parameter_value)
    end

    it 'delegates chip payload generation to EducateUserQuickActionParameters with an empty hash' do
      expect(
        ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::EducateUserQuickActionParameters
      ).to receive(:template_parameter_values).with({}).and_call_original
      service.send(:template_params)
    end
  end

  describe '#channel_context (private)' do
    it 'returns user_email and GCHAT channel_type' do
      ctx = service.send(:channel_context)
      expect(ctx[:user_email]).to eq(@requester.email)
      expect(ctx[:channel_type]).to eq('GCHAT')
    end
  end
end
