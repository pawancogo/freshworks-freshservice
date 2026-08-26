# frozen_string_literal: true
require_relative '../../lib/time_off/public/find_users_in_time_off.rb'

RSpec.describe TimeOff::Public::FindUsersInTimeOff, type: :unit do
  describe '#call' do
    let(:time) { Time.now.getlocal }

    before do
      time_zone_mock = double('TimeZone', now: time)
      allow(Time).to receive(:zone).and_return(time_zone_mock)
    end

    it 'calls the TimeOff::Services::TimeOffAgentsFinder with the correct arguments' do
      finder = class_double('TimeOff::Services::TimeOffAgentsFinder').as_stubbed_const
      expect(finder).to receive(:call).with(time: time)

      described_class.call(time: time)
    end

    it 'uses the current time if no time is provided' do
      allow(Time).to receive(:now).and_return(time)
      finder = class_double('TimeOff::Services::TimeOffAgentsFinder').as_stubbed_const
      expect(finder).to receive(:call).with(time: time)

      described_class.call
    end

    context 'when an exception occurs' do
      let(:error) { StandardError.new('Test error') }
      let(:logger) { class_double('AgentAvailability::Logger').as_stubbed_const }

      before do
        finder = class_double('TimeOff::Services::TimeOffAgentsFinder').as_stubbed_const
        allow(finder).to receive(:call).and_raise(error)
        allow(logger).to receive(:error)
      end

      it 'logs the exception and returns empty array' do
        result = described_class.call(time: time)

        expect(result).to eq([])
        expect(logger).to have_received(:error).with(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: 'Error in FIND_USERS_IN_TIME_OFF service',
          exception: error
        )
      end

      it 'logs the exception when called without time parameter' do
        result = described_class.call

        expect(result).to eq([])
        expect(logger).to have_received(:error).with(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: 'Error in FIND_USERS_IN_TIME_OFF service',
          exception: error
        )
      end
    end
  end
end
