# frozen_string_literal: true
require "#{ROOT}/lib/agent_availability/account/update_handler"
RSpec.describe AgentAvailability::Account::UpdateHandler, type: :unit do
  let(:business_calendar_ids) { [1, 2] }
  let(:availability_updater_instance) { instance_double('BusinessHour::AgentsAvailabilityUpdater', call: true) }
  let(:account) { instance_double('Account', id: 123) }

  subject(:handler) { described_class.new(business_calendar_ids: business_calendar_ids, account: account, availability_updater_class: BusinessHour::AgentsAvailabilityUpdater) }

  before do
    stub_const('BusinessHour::AgentsAvailabilityUpdater', class_double('BusinessHour::AgentsAvailabilityUpdater').as_stubbed_const)
    stub_const('AgentAvailability::Logger', class_double('AgentAvailability::Logger').as_stubbed_const)
    allow(BusinessHour::AgentsAvailabilityUpdater).to receive(:new).and_return(availability_updater_instance)
    allow(AgentAvailability::Logger).to receive(:error)
  end

  describe '#initialize' do
    it 'initialize with all arguments' do
      expect(handler.business_calendar_ids).to eq(business_calendar_ids)
      expect(handler.availability_updater_class).to eq(BusinessHour::AgentsAvailabilityUpdater)
      expect(handler.account).to eq(account)
    end
  end

  describe '#call' do
    context 'when there are no errors' do
      it 'calls the availability updater for each business calendar id' do
        handler.call
        business_calendar_ids.each do |business_calendar_id|
          expect(BusinessHour::AgentsAvailabilityUpdater).to have_received(:new).with(business_calendar_id: business_calendar_id).once
        end
        expect(availability_updater_instance).to have_received(:call).exactly(business_calendar_ids.size).times
        expect(AgentAvailability::Logger).not_to receive(:error)
      end
    end

    context 'when there is an exception' do
      let(:error) { StandardError.new("Something went wrong") }

      before do
        allow(BusinessHour::AgentsAvailabilityUpdater).to receive(:new).with(business_calendar_id: 1).and_return(availability_updater_instance)
        allow(BusinessHour::AgentsAvailabilityUpdater).to receive(:new).with(business_calendar_id: 2).and_raise(error)
      end

      it 'logs the exception and continues processing other calendars' do
        allow(AgentAvailability::Logger).to receive(:error)

        expect { handler.call }.not_to raise_error

        expect(AgentAvailability::Logger).to have_received(:error).once
        expect(AgentAvailability::Logger).to have_received(:error).with(
          tag: 'AGENT-AVAILABILITY-UPDATE',
          message: "Error while updating availability of agents for account: #{account.id} for calendar: 2",
          exception: error
        )
      end
    end
  end
end
