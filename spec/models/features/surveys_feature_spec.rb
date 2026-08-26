# frozen_string_literal: true
require 'spec_helper'

describe SurveysFeature do
  context '#post_trigger_signup_callbacks' do
    before(:each) do
      @account.features.surveys.destroy if @account.features_included?(:surveys)
      @account.clear_account_features_cache
      @account.reload
    end

    it 'Should create survey serv account when csat_survey_serv feature is enabled' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
        @account.features.surveys.create
        job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |i| i['class'].eql?(Csat::TenantWorker.to_s) }
        expect(job).to be_present
      end
    end

    it 'Should not create survey serv account when csat_survey_serv feature is disabled' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
        @account.features.surveys.create
        job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |i| i['class'].eql?(Csat::TenantWorker.to_s) }
        expect(job).to be_nil
      end
    end

    it 'Should create survey serv account when trigger_post_signup_callbacks is executed' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
        described_class.new.trigger_post_signup_callbacks
        job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |i| i['class'].eql?(Csat::TenantWorker.to_s) }
        expect(job).to be_present
      end
    end

    it 'Should not create survey serv account when trigger_post_signup_callbacks is executed and csat_survey_serv feature is diabled' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
        described_class.new.trigger_post_signup_callbacks
        job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |i| i['class'].eql?(Csat::TenantWorker.to_s) }
        expect(job).to be_nil
      end
    end
  end
end
