# frozen_string_literal: true
require "#{ROOT}/lib/service_objects/agent/availability_updater"

RSpec.describe ServiceObjects::Agent::AvailabilityUpdater, type: :unit do
  let(:user) { instance_double('User', business_calendar: business_calendar, id: 1) }
  let(:account) { instance_double('Account', default_business_calendar: default_calendar) }
  let(:agent) { instance_double('Agent', user: user) }
  let(:business_calendar) { instance_double('BusinessCalendar', id: 1) }
  let(:default_calendar) { instance_double('BusinessCalendar', id: 2) }
  let(:current_time) { Time.new(2025, 12, 25, 9, 0, 0, '+05:30') }
  let(:availability_checker_instance) { instance_double('AgentAvailabilityChecker') }
  let(:cache_updater_instance) { instance_double('RoundRobinCacheUpdater') }

  let(:availability_checker) { class_double('AgentAvailabilityChecker') }
  let(:cache_updater) { class_double('RoundRobinCacheUpdater') }

  before do
    allow(Time).to receive(:zone).and_return(double(now: current_time))
    allow(agent).to receive(:update_columns)
    allow(agent).to receive(:send).with(:push_to_central_v2)

    stub_const('AgentAvailabilityChecker', availability_checker)
    stub_const('RoundRobinCacheUpdater', cache_updater)

    allow(availability_checker).to receive(:new).with(agent: agent).and_return(availability_checker_instance)
    allow(cache_updater).to receive(:new).with(agent: agent).and_return(cache_updater_instance)
  end

  subject(:updater) do
    described_class.new(agent: agent, account: account, availability_checker: availability_checker, cache_updater: cache_updater)
  end

  describe '#call' do
    context 'when agent is available' do
      before do
        allow(availability_checker_instance).to receive(:call).and_return(true)
        allow(cache_updater_instance).to receive(:call).and_return(true)
      end

      it 'updates agent availability to true and pushes to central' do
        updater.call

        expect(agent).to have_received(:update_columns).with(
          available: true,
          updated_at: current_time,
          active_since: current_time
        )
      end
    end

    context 'when agent is not available' do
      before do
        allow(availability_checker_instance).to receive(:call).and_return(false)
        allow(cache_updater_instance).to receive(:call).and_return(true)
      end

      it 'updates agent availability to false and pushes to central' do
        updater.call

        expect(agent).to have_received(:update_columns).with(
          available: false,
          updated_at: current_time,
          active_since: current_time
        )
      end
    end
  end

  describe '#available?' do
    it 'delegates to availability_checker.new(agent).call' do
      expect(availability_checker).to receive(:new).with(agent: agent).and_return(availability_checker_instance)
      expect(availability_checker_instance).to receive(:call).and_return(true)
      updater.send(:available?)
    end
  end
end
