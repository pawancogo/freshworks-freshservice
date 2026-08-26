# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Dst::TransitionScheduleWorker, type: :worker do
  subject(:worker) { described_class.new }

  let(:planner) { instance_double(Dst::NextTransitionPlanner, schedule_all_from_used_timezones: nil) }

  before do
    allow(Dst::NextTransitionPlanner).to receive(:new).and_return(planner)
  end

  describe '#perform' do
    it 'instantiates planner with to_invoke and calls schedule_all_from_used_timezones' do
      worker.perform({})

      expect(Dst::NextTransitionPlanner).to have_received(:new).with(to_invoke: 'dst_transition_timescore_update')
      expect(planner).to have_received(:schedule_all_from_used_timezones).with(no_args)
    end
  end

  describe 'sidekiq_options' do
    it 'uses queue :schedule_in_kairos' do
      expect(described_class.get_sidekiq_options['queue']).to eq(:schedule_in_kairos)
    end

    it 'sets retry to 3' do
      expect(described_class.get_sidekiq_options['retry']).to eq(3)
    end
  end
end
