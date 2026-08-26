# frozen_string_literal: true
require 'spec_helper'
RSpec.describe TrialSubscriptionsController, type: :controller, v2_controller: true do
  include JsonPattern
  before { setup }

  context 'without trialsubscription deligator' do

    before(:each) do
      @account.trial_subscriptions.all.each(&:delete)
      allow_any_instance_of(Account).to(receive(:try_higher_plan_enabled?).and_return(true))
      allow(BaseRedis).to(receive(:smembers).and_return([@account.id.to_s]))
      Sidekiq::Worker.clear_all
      subscription = @account.subscription
      if subscription.subscription_plan_id != SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth] || subscription.state != Billing::Constants::ACTIVE
        subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
        subscription.state = Billing::Constants::ACTIVE
        subscription.save!
        @account.subscription.reload
      end
    end

    after(:each) do
      @account.trial_subscriptions.all.each(&:delete)
    end

    it 'already active trial subscription' do
      @account.trial_subscriptions.create!(from_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter], trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise], status: ExplorePlan::TrialSubscription::TRIAL_STATUSES[:active], actor: Account.current.users.first, ends_at: Time.now.utc)
      params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]}
      post :create, params: construct_params(params_hash)[:params]
      expect(response.status).to(eq(400))
      match_json([bad_request_error_pattern(:trial_plan, :explore_plan_already_active)])
    end

    it 'create with existing trial subscription' do
      params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth] }
      post :create, params: construct_params(params_hash)[:params]
      expect(response.status).to(eq(400))
      match_json([bad_request_error_pattern(:trial_plan, :explore_plan_downgrade_error, trial_plan: SubscriptionPlan::SUBSCRIPTION_PLAN_IDS[12])])
    end

    it 'creating trial within interval period' do
      @account.trial_subscriptions.create!(from_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter], trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise], status: ExplorePlan::TrialSubscription::TRIAL_STATUSES[:active], actor: Account.current.users.first, ends_at: Time.now.utc)
      t = @account.trial_subscriptions.last
      t.status = ExplorePlan::TrialSubscription::TRIAL_STATUSES[:inactive]
      t.ends_at -= 89.days
      t.save!
      params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
      post :create, params: construct_params(params_hash)[:params]
      expect(response.status).to(eq(400))
    end

    context 'with trialsubscription deligator' do

      before(:each) do
        allow_any_instance_of(TrialSubscriptionsDelegator).to(receive(:valid?).and_return(true))
      end

      it 'try higher plan feature not present' do
        allow_any_instance_of(Account).to(receive(:try_higher_plan_enabled?).and_return(false))
        params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
        post :create, params: construct_params(params_hash)[:params]
        expect(response.status).to(eq(403))
        expect(base_error_pattern('explore_plan_not_supported')[:message]).to(eq(JSON.parse(response.body)['message']))
      end

      it 'trial subscription features added' do
        enterprise_feature_list = Account::PLANS_AND_FEATURES[:enterprise][:features].dup
        @account.remove_features(enterprise_feature_list)
        params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
        post :create, params: construct_params(params_hash)[:params]
        expect(response.status).to(eq(204))
        result = @account.features_included?(:audit_log)
        expect(true).to(eq(result))
      end

      it 'create with valid plan' do
        params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]}
        post :create, params: construct_params(params_hash)[:params]
        expect(204).to(eq(response.status))
      end

      it 'create with enqueued job trial subscription expiry reminder' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
          post :create, params: construct_params(params_hash)[:params]
          expect('trial_subscription_expiry_reminder').to(eq(Scheduler::KairosScheduler.jobs.second['args'].first['webhook_params']['to_invoke']))
          expect('enque_job').to(eq(Scheduler::KairosScheduler.jobs.second['args'].first['method']))
        end
      end

      it 'create with enqueued job rollback upgraded trial subscription' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
          post :create, params: construct_params(params_hash)[:params]
          expect('rollback_upgraded_trial_subscription').to(eq(Scheduler::KairosScheduler.jobs.first['args'].first['webhook_params']['to_invoke']))
          expect('enque_job').to(eq(Scheduler::KairosScheduler.jobs.first['args'].first['method']))
        end
      end

      it 'create with invalid plan' do
        params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:sprout] }
        post :create, params: construct_params(params_hash)[:params]
        expect(response.status).to(eq(400))
        match_json([bad_request_error_pattern(:trial_plan, :not_included, list: SubscriptionPlan::SUBSCRIPTION_PLAN_IDS.keys[(10..-1)].join(','))])
      end

      it 'create with wrong data type value' do
        params_hash = { trial_plan: Faker::Name.name }
        post :create, params: construct_params(params_hash)[:params]
        expect(response.status).to(eq(400))
        match_json([bad_request_error_pattern(:trial_plan, :datatype_mismatch, expected_data_type: 'Integer', prepend_msg: :input_received, given_data_type: (String))])
      end

      it 'create with no plan id' do
        post :create, params: construct_params({})[:params]
        expect(response.status).to(eq(400))
        match_json([bad_request_error_pattern(:trial_plan, :missing_field)])
        params_hash = { trial_plan: nil }
        post :create, params: construct_params(params_hash)[:params]
        expect(response.status).to(eq(400))
        match_json([bad_request_error_pattern(:trial_plan, :blank)])
      end

      it 'creating trial within interval period with skip validation' do
        params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
        post :create, params: construct_params(params_hash)[:params]
        expect(response.status).to(eq(204))
        t = @account.trial_subscriptions.last
        t.status = ExplorePlan::TrialSubscription::TRIAL_STATUSES[:inactive]
        t.ends_at -= ExplorePlan::TrialSubscription::TRIAL_INTERVAL_IN_DAYS.days
        t.skip_validation_type = ExplorePlan::TrialSubscription::VALIDATION_TYPE[:waiting_period]
        t.save!
        params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
        post :create, params: construct_params(params_hash)[:params]
        expect(response.status).to(eq(204))
      end

      it 'trial subscription with no privilege' do
        params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
        allow_any_instance_of(User).to(receive(:privilege?).and_return(false))
        post :create, params: construct_params(params_hash)[:params]
        expect(response.status).to(eq(403))
        match_json(request_error_pattern(:access_denied))
      end

      it 'trial subscription cancellation with no active plan' do
        params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
        post :create, params: construct_params(params_hash)[:params]
        t = Account.current.trial_subscriptions.last
        t.status = ExplorePlan::TrialSubscription::TRIAL_STATUSES[:inactive]
        t.save!
        put :cancel, params: construct_params({})[:params]
        assert_response(404)
      end

      it 'trial subscription cancellation' do
        stub_request(:get, 'https://www.workato.com/api/managed_users/E1/recipes').
        with(
          headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer dummy',
          'Content-Type' => 'application/json',
          'User-Agent' => 'Freshdesk'
          }).
        to_return(status: 200, body: '', headers: {})
        params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
        post :create, params: construct_params(params_hash)[:params]
        expect(response.status).to(eq(204))
        put :cancel, params: construct_params({})[:params]
        assert_response(204)
      end

      it 'trial subscription features deleted' do
        stub_request(:get, 'https://www.workato.com/api/managed_users/E1/recipes').
        with(
          headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer dummy',
          'Content-Type' => 'application/json',
          'User-Agent' => 'Freshdesk'
          }).
        to_return(status: 200, body: '', headers: {})
        params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
        post :create, params: construct_params(params_hash)[:params]
        expect(response.status).to(eq(204))
        put :cancel, params: construct_params({})[:params]
        assert_response(204)
        result = @account.features.exclude?(:audit_log)
        expect(true).to(eq(result))
      end

      it 'trial subscription cancellation with no privilege' do
        allow_any_instance_of(User).to(receive(:privilege?).and_return(false))
        put :cancel, params: construct_params({})[:params]
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      end

      it 'trial subscription cancellation end at' do
        stub_request(:get, 'https://www.workato.com/api/managed_users/E1/recipes').
        with(
          headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer dummy',
          'Content-Type' => 'application/json',
          'User-Agent' => 'Freshdesk'
          }).
        to_return(status: 200, body: '', headers: {})
        params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
        post :create, params: construct_params(params_hash)[:params]
        assert_response(204)
        put :cancel, params: construct_params({})[:params]
        trial_subscription = Account.current.trial_subscriptions.last
        expect(trial_subscription.days_left_until_next_trial).to(eq(ExplorePlan::TrialSubscription::TRIAL_INTERVAL_IN_DAYS))
      end

      it 'trial subscription cancellation failure' do
        params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
        post :create, params: construct_params(params_hash)[:params]
        assert_response(204)
        allow_any_instance_of(ExplorePlan::TrialSubscription).to(receive(:update_trial).and_return(false))
        put :cancel, params: construct_params({})[:params]
        expect(response.status).to(eq(500))
      end

      it 'cancellation with dequeued job rollback upgraded trial subscription' do
        stub_request(:get, 'https://www.workato.com/api/managed_users/E1/recipes').
        with(
          headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer dummy',
          'Content-Type' => 'application/json',
          'User-Agent' => 'Freshdesk'
          }).
        to_return(status: 200, body: '', headers: {})
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
          post :create, params: construct_params(params_hash)[:params]
          put :cancel, params: construct_params({})[:params]
          expect('rollback_upgraded_trial_subscription').to(eq(Scheduler::KairosScheduler.jobs.third['args'].first['webhook_params']['to_invoke']))
          expect('deque_job').to(eq(Scheduler::KairosScheduler.jobs.third['args'].first['method']))
        end
      end

      it 'cancellation with dequeued job trial subscription expiry reminder' do
        stub_request(:get, 'https://www.workato.com/api/managed_users/E1/recipes').
        with(
          headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer dummy',
          'Content-Type' => 'application/json',
          'User-Agent' => 'Freshdesk'
          }).
        to_return(status: 200, body: '', headers: {})
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          params_hash = { trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise] }
          post :create, params: construct_params(params_hash)[:params]
          put :cancel, params: construct_params({})[:params]
          expect('trial_subscription_expiry_reminder').to(eq(Scheduler::KairosScheduler.jobs.fourth['args'].first['webhook_params']['to_invoke']))
          expect('deque_job').to(eq(Scheduler::KairosScheduler.jobs.fourth['args'].first['method']))
        end
      end

      it 'trial plan record presence' do
        trial_subscription_delegator = TrialSubscriptionsDelegator.new({}, :create)
        expect(trial_subscription_delegator.errors.empty?).to(eq(true))
      end
    end
  end
end
