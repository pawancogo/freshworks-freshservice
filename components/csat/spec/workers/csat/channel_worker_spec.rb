# frozen_string_literal: true

require 'rails_helper'

module Csat
  RSpec.describe ChannelWorker, type: :worker do
    describe '#perform' do
      let(:args) do
        {
          action: :update,
          params: {
            survey_id: '12345',
            channels: %w(email slack),
            channel_params: {
              schedule_info: {
                survey_link_expiry_in_days: 30,
                remind_in: [3, 5, 7]
              }
            }
          }
        }
      end

      it 'calls the ChannelService with correct arguments' do
        expect(ChannelService).to receive(:call).with(action: args[:action], params: args[:params])
        described_class.new.perform(args)
      end

      context 'when ChannelService raises an error' do
        before do
          allow(ChannelService).to receive(:call).and_raise(StandardError.new('Some error'))
        end

        it 'does not retry the job' do
          expect do
            described_class.new.perform(args)
          end.to raise_error(StandardError, 'Some error')
        end

        it 'does not enqueue the job again' do
          expect(ChannelWorker.jobs.size).to eq(0)
        end
      end

      context 'when performing a different action' do
        let(:different_args) do
          {
            action: :create,
            params: {
              survey_id: '67890',
              channels: ['ms_teams'],
              channel_params: {
                schedule_info: {
                  survey_link_expiry_in_days: 15,
                  remind_in: [1, 4]
                }
              }
            }
          }
        end

        it 'calls ChannelService with the different arguments' do
          expect(ChannelService).to receive(:call).with(action: different_args[:action], params: different_args[:params])
          described_class.new.perform(different_args)
        end
      end
    end
  end
end
