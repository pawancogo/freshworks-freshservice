# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AgentAvailability::TimeScoreUpdaterOnDstWorker, type: :worker do
  subject(:worker) { described_class.new }

  before do
    allow(AgentAvailability::TimeScoreUpdaterOnDst).to receive(:call)
    allow(TaggedLogWriter).to receive(:info)
  end

  describe '#perform' do
    context 'when timezones is empty' do
      it 'returns without calling TimescoreUpdaterOnDst' do
        worker.perform({ timezones: [] })

        expect(AgentAvailability::TimeScoreUpdaterOnDst).not_to have_received(:call)
      end

      it 'does not log via TaggedLogWriter' do
        worker.perform({ timezones: [] })

        expect(TaggedLogWriter).not_to have_received(:info)
      end
    end

    context 'when timezones is present' do
      let(:timezones) { ['America/Chicago', 'America/New_York'] }
      let(:args) { { timezones: timezones } }

      it 'calls TimescoreUpdaterOnDst with the timezones' do
        worker.perform(args)

        expect(AgentAvailability::TimeScoreUpdaterOnDst).to have_received(:call).with(timezones)
      end

      it 'logs trigger via TaggedLogWriter with timezones and tag' do
        worker.perform(args)

        expect(TaggedLogWriter).to have_received(:info).with(
          msg: "DST timescore update triggered for timezones=#{timezones}",
          tag: 'AgentAvailability::TimeScoreUpdaterOnDstWorker'
        )
      end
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
