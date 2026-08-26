# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::CallbackProcessor do
  let(:params) do
    {
      payload: {
        balances: [
          {
            value: 100,
            threshold: 50
          }
        ]
      }
    }
  end

  describe '#call' do
    context 'when va session configs are already present' do
      it 'updates the session balance' do
        Account.current.configs.new(config_type: Config::TYPES[:va_session]).update(config: { balance: 1100, threshold: 550 }.with_indifferent_access)

        # Run the processor
        ServiceBot::CallbackProcessor.new(params: params).call

        # Re-fetch updated config before checking
        updated_config = Account.current.configs.va_session.reload.config

        expect(updated_config).to include("balance" => 1100, "threshold" => 550)
      end
    end

    context 'when there are no current configs' do
      it 'creates new configs and updates the session balance' do
        Account.current&.configs&.va_session&.destroy

        # Run the processor
        ServiceBot::CallbackProcessor.new(params: params).call

        # Re-fetch updated config before checking
        updated_config = Account.current.configs.va_session.reload.config

        expect(updated_config).to include("remaining_balance" => 100, "total_threshold" => 50)
      end
    end

    describe '#threshold reached cases' do

      context 'when threshold is reached' do
        it 'calls ServiceBot::PushVaBillingNotification' do
          allow_any_instance_of(ServiceBot::CallbackProcessor).to receive(:threshold_reached?).and_return(true)
          allow_any_instance_of(ServiceBot::CallbackProcessor).to receive(:exceeded_thresholds).and_return([80])
          notification_instance = ServiceBot::PushVaBillingNotification.new
          allow(ServiceBot::PushVaBillingNotification).to receive(:new).and_return(notification_instance)
          expect(notification_instance).to receive(:call)
          ServiceBot::CallbackProcessor.new(params: params).call
        end
      end

      context 'when threshold is not reached' do
        it 'does not call ServiceBot::PushVaBillingNotification' do
          params[:payload][:balances][0][:value] = 21
          params[:payload][:balances][0][:threshold] = 100
          notification_instance = ServiceBot::PushVaBillingNotification.new
          allow(ServiceBot::PushVaBillingNotification).to receive(:new).and_return(notification_instance)
          allow_any_instance_of(ServiceBot::CallbackProcessor).to receive(:exceeded_thresholds).and_return([])
          expect(notification_instance).not_to receive(:call)
          ServiceBot::CallbackProcessor.new(params: params).call

        end
      end

    end
  end
end
