# frozen_string_literal: true
require "#{ROOT}/lib/agent_availability_checker"

RSpec.describe AgentAvailabilityChecker, type: :unit do
  let(:account) { double('Account') }
  let(:agent) { double('Agent', user: user) }
  let(:user) { double('User', id: 123) }
  let(:business_calendar) { double('BusinessCalendar', id: 456) }
  let(:default_calendar) { double('BusinessCalendar', id: 1) }
  let(:validator_class) { class_double('BusinessHour::WorkingHoursValidator') }
  let(:validator_instance) { instance_double('BusinessHour::WorkingHoursValidator') }
  let(:time_off_finder_class) { class_double('TimeOff::Services::TimeOffAgentsFinder') }

  before do
    stub_const('BusinessHour::WorkingHoursValidator', validator_class)
    stub_const('TimeOff::Services::TimeOffAgentsFinder', time_off_finder_class)
    stub_const('Account', class_double('Account').as_stubbed_const)

    allow(Account).to receive(:current).and_return(account)
    allow(validator_class).to receive(:new).and_return(validator_instance)
    allow(validator_instance).to receive(:valid?).and_return(true)
  end

  describe '#call' do
    subject(:checker) do
      described_class.new(agent: agent, validator_class: validator_class, account: account, time_off_finder_class: time_off_finder_class)
    end

    context 'when user is in time off' do
      before do
        allow(user).to receive(:business_calendar).and_return(business_calendar)
        allow(account).to receive(:default_business_calendar).and_return(default_calendar)
        allow(time_off_finder_class).to receive(:call).and_return([user.id])
      end

      it 'returns false' do
        expect(checker.call).to be false
      end
    end

    context 'when user is available and has calendar' do
      before do
        allow(user).to receive(:business_calendar).and_return(business_calendar)
        allow(time_off_finder_class).to receive(:call).and_return([])
      end

      it 'returns true during working hours' do
        allow(validator_instance).to receive(:valid?).and_return(true)
        expect(checker.call).to be true
      end

      it 'returns false outside working hours' do
        allow(validator_instance).to receive(:valid?).and_return(false)
        expect(checker.call).to be false
      end
    end

    context 'when user has no calendar' do
      before do
        allow(user).to receive(:business_calendar).and_return(nil)
        allow(account).to receive(:default_business_calendar).and_return(business_calendar)
        allow(time_off_finder_class).to receive(:call).and_return([])
      end

      it 'uses default calendar and returns true' do
        expect(checker.call).to be true
      end
    end
  end

  describe '#calendar' do
    subject(:checker) do
      described_class.new(agent: agent, validator_class: validator_class, account: account, time_off_finder_class: time_off_finder_class)
    end

    context 'when user has calendar' do
      before { allow(user).to receive(:business_calendar).and_return(business_calendar) }

      it 'returns the user business calendar' do
        expect(checker.send(:calendar)).to eq(business_calendar)
      end
    end

    context 'when user has no calendar' do
      before do
        allow(user).to receive(:business_calendar).and_return(nil)
        allow(account).to receive(:default_business_calendar).and_return(default_calendar)
      end

      it 'returns the default calendar' do
        expect(checker.send(:calendar)).to eq(default_calendar)
      end
    end
  end

  describe '#users_in_time_off' do
    subject(:checker) do
      described_class.new( agent: agent, validator_class: validator_class, account: account, time_off_finder_class: time_off_finder_class)
    end

    it 'calls time_off_finder_class and returns result' do
      allow(time_off_finder_class).to receive(:call).and_return([42])
      expect(checker.send(:users_in_time_off)).to eq([42])
    end
  end
end
