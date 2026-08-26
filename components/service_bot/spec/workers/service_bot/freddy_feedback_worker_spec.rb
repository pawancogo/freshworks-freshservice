# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyFeedbackWorker do
  let(:worker) { described_class.new }

  describe '#perform' do
    context 'when raise a ticket button is clicked' do
      it 'should send feedback to freddy' do
        Sidekiq::Worker.clear_all
        payload = { feedback_data: { is_helpful: false, event_source: 'freshchannels::ms_teams', trace_id: '1234'} }
        job_count = Sidekiq::Queues.jobs_by_queue['realtime_high'].count
        ServiceBot::Freddy::Feedback::ClickRaiseTicket.new(params: payload[:feedback_data], trace_id: payload[:feedback_data][:trace_id]).call
        worker.perform(payload)
        expect(Sidekiq::Queues.jobs_by_queue['realtime_high'].count).to be_eql(job_count + 1)
      end
    end

    context 'when place request button is clicked' do
      it 'should send feedback to freddy' do
        Sidekiq::Worker.clear_all
        payload = { feedback_data: {is_helpful: true, event_source: 'freshchannels::ms_teams', item_display_id: 1, trace_id: '1234'} }
        job_count = Sidekiq::Queues.jobs_by_queue['realtime_high'].count
        ServiceBot::Freddy::Feedback::ClickPlaceRequest.new(params: payload[:feedback_data], trace_id: payload[:feedback_data][:trace_id]).call
        worker.perform(payload)
        expect(Sidekiq::Queues.jobs_by_queue['realtime_high'].count).to be_eql(job_count + 1)
      end
    end
  end
end
