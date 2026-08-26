# frozen_string_literal: true
require 'spec_helper'
require 'sidekiq/testing'

describe Subscription do
  context 'when suspended' do
    before(:each) do
      @account.subscription.reload
    end

    it 'should enqueue FV deactivate job for state changed from trial' do
      no_of_messages = 0
      @account.subscription.update(state: Subscription::TRIAL)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        @account.subscription.state = Subscription::SUSPENDED
        @account.subscription.save(validate: false)
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          no_of_messages += 1 if job['class'] == 'Itil::AnalyticReports::FeatureUpdate' and job['args'][0]['action'] == 'deactivate'
        end
        expect(no_of_messages).to eq(1)
      end
    end

    it 'should enqueue FV deactivate job for state changed from active' do
      no_of_messages = 0
      @account.subscription.update(state: Subscription::ACTIVE)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        @account.subscription.state = Subscription::SUSPENDED
        @account.subscription.save(validate: false)
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          no_of_messages += 1 if job['class'] == 'Itil::AnalyticReports::FeatureUpdate' and job['args'][0]['action'] == 'deactivate'
        end
        expect(no_of_messages).to eq(1)
      end
    end

    it 'should enqueue FV deactivate job for state changed from free' do
      no_of_messages = 0
      @account.subscription.state = Subscription::FREE
      @account.subscription.save(validate: false)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        @account.subscription.state = Subscription::SUSPENDED
        @account.subscription.save(validate: false)
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          no_of_messages += 1 if job['class'] == 'Itil::AnalyticReports::FeatureUpdate' and job['args'][0]['action'] == 'deactivate'
        end
        expect(no_of_messages).to eq(1)
      end
    end

    it 'should enqueue FV deactivate job for state changed from restricted' do
      no_of_messages = 0
      @account.subscription.update(state: Subscription::RESTRICTED)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        @account.subscription.state = Subscription::SUSPENDED
        @account.subscription.save(validate: false)
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          no_of_messages += 1 if job['class'] == 'Itil::AnalyticReports::FeatureUpdate' and job['args'][0]['action'] == 'deactivate'
        end
        expect(no_of_messages).to eq(1)
      end
    end
  end

  context 'when reactivated' do
    before(:each) do
      @account.subscription.reload
      @account.subscription.update(state: Subscription::SUSPENDED)
      Sidekiq::Worker.clear_all
    end

    it 'should enqueue FV activate job for state changed to trial' do
      no_of_messages = 0
      Sidekiq::Testing.fake! do
        @account.subscription.state = Subscription::TRIAL
        @account.subscription.save(validate: false)
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          no_of_messages += 1 if job['class'] == 'Itil::AnalyticReports::FeatureUpdate' and job['args'][0]['action'] == 'activate'
        end
        expect(no_of_messages).to eq(1)
      end
    end

    it 'should enqueue FV activate job for state changed to active' do
      @account.features.instance_management.create
      no_of_messages = 0
      Sidekiq::Testing.fake! do
        @account.subscription.state = Subscription::ACTIVE
        @account.subscription.save(validate: false)
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          no_of_messages += 1 if job['class'] == 'Itil::AnalyticReports::FeatureUpdate' and job['args'][0]['action'] == 'activate'
        end
        expect(no_of_messages).to eq(1)
      end
      @account.features.instance_management.destroy
    end

    it 'should enqueue FV activate job for state changed to free' do
      no_of_messages = 0
      Sidekiq::Testing.fake! do
        @account.subscription.state = Subscription::FREE
        @account.subscription.save(validate: false)
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          no_of_messages += 1 if job['class'] == 'Itil::AnalyticReports::FeatureUpdate' and job['args'][0]['action'] == 'activate'
        end
        expect(no_of_messages).to eq(1)
      end
    end

    it 'should enqueue FV activate job for state changed to restricted' do
      no_of_messages = 0
      Sidekiq::Testing.fake! do
        @account.subscription.state = Subscription::RESTRICTED
        @account.subscription.save(validate: false)
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          no_of_messages += 1 if job['class'] == 'Itil::AnalyticReports::FeatureUpdate' and job['args'][0]['action'] == 'activate'
        end
        expect(no_of_messages).to eq(1)
      end
    end
  end

  context 'when neither suspended nor reactivated' do
    it 'should not enqueue FV activate/deactivate job for any other state change' do
      no_of_messages = 0
      @account.subscription.update(state: Subscription::TRIAL)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        @account.subscription.state = Subscription::ACTIVE
        @account.subscription.save(validate: false)
        Sidekiq::Queues.jobs_by_queue['bulk_actions']&.each do |job|
          no_of_messages += 1 if job['class'] == 'Itil::AnalyticReports::FeatureUpdate' and %w('deactivate', 'activate').include?(job['args'][0]['action'])
        end
        expect(no_of_messages).to eq(0)
      end
    end
  end

  context 'when subscription gets activated' do
    before(:each) do
      @account.clear_subscription_from_cache
      @account.subscription.update(state: Subscription::TRIAL)
      @account.subscription.reload
      @account.features.major_incident.destroy
    end

    it 'removes attachments_from_cdn feature' do
      @account.subscription.update(state: Subscription::ACTIVE)
      expect(@account.features_included?(:attachments_from_cdn)).to be_falsey
    end

    context 'when subscription gets activated' do
      context 'when plan is premium' do
        before do
          subscription = @account.subscription
          # enterprise is included in premium as well.
          subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
          subscription.save(validate: false)
        end

        context 'alert alert_management feature' do
          it 'seeds display_alert_management feature if alert_management feature is available' do
            allow_any_instance_of(Account).to receive(:features_included?).and_call_original
            allow_any_instance_of(Account).to receive(:features_included?).with(:alert_management).and_return(true)
            allow_any_instance_of(Account).to receive(:enable_display_alert_intelligence?).and_return(true)
            allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
            @account.subscription.update(state: Subscription::ACTIVE)
            expect_any_instance_of(Account).to receive(:features_included?).with(:display_alert_intelligence).and_call_original
            expect(@account.features_included?(:display_alert_intelligence)).to be_truthy
          end

          it 'does not seed display_alert_management if alert_management feature is absent' do
            allow_any_instance_of(Account).to receive(:features_included?).and_call_original
            allow_any_instance_of(Account).to receive(:features_included?).with(:alert_management).and_return(false)
            allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
            @account.subscription.update(state: Subscription::ACTIVE)
            expect_any_instance_of(Account).to receive(:features_included?).with(:display_alert_intelligence).and_call_original
            expect(@account.features_included?(:display_alert_intelligence)).to be_falsey
          end
        end

        context '#create_major_incident_feature' do
          before(:each) do
            @account.features.major_incident.destroy
          end
          context 'when all conditions are met' do
            before(:each) do
              allow_any_instance_of(Subscription).to receive(:premium?).and_return(true)
              allow_any_instance_of(Subscription).to receive(:v3_plan?).and_return(true)
            end

            it 'adds the :major_incident feature' do
              @account.subscription.update(state: Subscription::ACTIVE)
              expect(@account.features_included?(:major_incident)).to be_truthy
            end
          end

          context 'when not a premium plan' do
            before do
              allow_any_instance_of(Subscription).to receive(:premium?).and_return(false)
            end

            it 'does not add the :major_incident feature' do
              @account.subscription.update(state: Subscription::ACTIVE)
              expect(@account.features_included?(:major_incident)).to be_falsey
            end
          end

          context 'when not a v3 plan' do
            before do
              allow_any_instance_of(Subscription).to receive(:v3_plan?).and_return(false)
            end

            it 'does not add the :major_incident feature' do
              @account.subscription.update(state: Subscription::ACTIVE)
              expect(@account.features_included?(:major_incident)).to be_falsey
            end
          end

          context 'when is a sandbox' do
            before do
              allow_any_instance_of(Subscription).to receive(:is_sandbox?).and_return(true)
            end

            it 'does not add the :major_incident feature' do
              @account.subscription.update(state: Subscription::ACTIVE)
              expect(@account.features_included?(:major_incident)).to be_falsey
            end
          end
        end
      end

      context 'when plan is not premium' do
        before do
          subscription = @account.subscription
          # growth is not included in premium.
          subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
          subscription.save(validate: false)
          @account.features.major_incident.destroy
        end

        it 'will does not create major incident feature' do
          @account.subscription.update(state: Subscription::ACTIVE)
          expect(@account.features_included?(:major_incident)).to be_falsy
        end

        it 'will not create display_alert_management feature' do
          @account.subscription.update(state: Subscription::ACTIVE)
          expect(@account.features_included?(:display_alert_intelligence)).to be_falsy
        end
      end
    end
  end
end
