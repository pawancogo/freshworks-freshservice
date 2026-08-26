# frozen_string_literal: true
require "#{ROOT}/lib/service_objects/agent/availability_mode_updater"
RSpec.describe ServiceObjects::Agent::AvailabilityModeUpdater, type: :unit do
  let(:agent) { double('Agent', availability_mode: nil, available: nil, save!: true) }
  let(:availability_checker) { class_double('AgentAvailabilityChecker') }
  let(:availability_mode) { 1 }
  let(:availability_checker_instance) { double('AgentAvailabilityChecker', call: true) }
  let(:current_time) { Time.new(2025, 12, 25, 9, 0, 0, '+05:30') }

  before do
    stub_const("::Agent::AVAILABILITY_UPDATE_MODES", { scheduled: 0, manual: 1 })
    stub_const('AgentAvailabilityChecker', class_double('AgentAvailabilityChecker').as_stubbed_const)
    allow(AgentAvailabilityChecker).to receive(:new).and_return(availability_checker_instance)
    allow(Time).to receive(:zone).and_return(double(now: current_time))
    allow(agent).to receive(:assign_attributes)
  end

  subject do
    described_class.new(agent: agent, availability_mode: availability_mode, availability_checker: availability_checker)
  end

  describe '#call' do
    context 'when switching from manual to scheduled availability update' do
      let(:availability_mode) { Agent::AVAILABILITY_UPDATE_MODES[:scheduled] }

      it 'assigns the availability_mode and updates available' do
        expect(agent).to receive(:availability_mode=).with(availability_mode)
        expect(subject).to receive(:available?).and_return(true)
        expect(agent).to receive(:assign_attributes).with(
          available: true,
          active_since: current_time
        )
        expect(agent).to receive(:save!)
        subject.call
      end
    end

    context 'when swithing from scheduled to manual availability update' do
      let(:availability_mode) { ::Agent::AVAILABILITY_UPDATE_MODES[:manual] }

      it 'assigns the availability_mode and does not update available' do
        expect(agent).to receive(:availability_mode=).with(availability_mode)
        expect(agent).not_to receive(:assign_attributes)
        expect(agent).to receive(:save!)
        subject.call
      end
    end
  end

  describe '#assign_availability_mode' do
    it 'sets the agent availability_mode' do
      expect(agent).to receive(:availability_mode=).with(availability_mode)
      subject.assign_availability_mode
    end
  end

  describe '#assign_availability' do
    it 'sets the agent available attribute' do
      allow(subject).to receive(:available?).and_return(false)
      expect(agent).to receive(:assign_attributes).with(
        available: false,
        active_since: current_time
      )
      subject.assign_availability
    end
  end

  describe '#available?' do
  it 'delegates to the availability_checker' do
    expect(availability_checker).to receive(:new).with(agent: agent).and_return(availability_checker_instance)
    expect(availability_checker_instance).to receive(:call).and_return(true)

    expect(subject.available?).to eq(true)
  end
end

  describe '#switched_to_schedule_based_update_mode?' do
    context 'when availability_mode is scheduled' do
      let(:availability_mode) { Agent::AVAILABILITY_UPDATE_MODES[:scheduled] }

      it 'returns true' do
        expect(subject.switched_to_schedule_based_update_mode?).to eq(true)
      end
    end

    context 'when availability_mode is not scheduled' do
      let(:availability_mode) { Agent::AVAILABILITY_UPDATE_MODES[:manual] }

      it 'returns false' do
        expect(subject.switched_to_schedule_based_update_mode?).to eq(false)
      end
    end
  end
end
