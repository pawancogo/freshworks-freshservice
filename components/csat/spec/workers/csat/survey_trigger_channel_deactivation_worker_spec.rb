# frozen_string_literal: true

require 'rails_helper'

module Csat
  RSpec.describe SurveyTriggerChannelDeactivationWorker, type: :worker do
    let(:channel_type) { 'service_bot_slack' }
    let(:survey_trigger) { FactoryBot.create(:csat_survey_trigger, channels: [{ 'type' => Csat::Constants::SLACK_CHANNEL, 'id' => 'SC_1' }, { 'type' => Csat::Constants::TEAMS_CHANNEL, 'id' => 'SC_2', 'hidden' => false }]) }

    subject(:worker) { described_class.new }

    before do
      allow(SidekiqWorker).to receive(:enqueue)
    end

    describe '#perform' do
      it 'deactivates the survey triggers and enqueues the delete action' do
        allow(SidekiqWorker).to receive(:enqueue).and_call_original
        expect { worker.perform(channel: channel_type) }
          .to change { survey_trigger.reload.channels.size }.by(-1)

        expect(SidekiqWorker).to have_received(:enqueue).with(
          Csat::ChannelWorker,
          action: :delete,
          params: hash_including(
            survey_id: survey_trigger.survey_id,
            channels: [{ 'type' => Csat::Constants::SLACK_CHANNEL, 'id' => 'SC_1' }]
          )
        )
      end

      it 'sets active to false if only one visible channel remains' do
        survey_trigger.update(channels: [{ 'type' => Csat::Constants::SLACK_CHANNEL, 'id' => 'SC_1' }])

        expect { worker.perform(channel: channel_type) }
          .to change { survey_trigger.reload.active }.to(false)
      end
    end
  end
end
