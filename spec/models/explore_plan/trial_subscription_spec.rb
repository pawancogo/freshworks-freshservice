# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ExplorePlan::TrialSubscription, type: :model do
  before_all do
    @user = add_new_user(@account).make_current
  end

  let(:sub_hash) { SubscriptionPlan::SUBSCRIPTION_PLAN_IDS.invert }
  let(:trial_statuses) { ExplorePlan::TrialSubscription::TRIAL_STATUSES }
  let(:trial_subscription) { ExplorePlan::TrialSubscription.create(actor: @user, from_plan: sub_hash['Starter'], trial_plan: sub_hash['Enterprise'], ends_at: Time.now.utc + 2.days, status: trial_statuses[:active]) }

  describe '#extend_trial' do
    context 'when days_count is positive' do
      it 'extends the trial' do
        trial_subscription.extend_trial(10)
        expect(trial_subscription.ends_at.utc.to_date).to eq(Time.now.utc.to_date + 12.days)
        expect(trial_subscription.trial_plan).to eq(sub_hash['Enterprise'])
      end
    end

    context 'when days_count is negative' do
      it 'it does not extend the trial' do
        trial_subscription.extend_trial(-10)
        expect(trial_subscription.ends_at.utc.to_date).to eq(Time.now.utc.to_date + 2.days)
      end
    end

    context 'when exception occurs' do
      it 'it should raise' do
        allow_any_instance_of(ExplorePlan::TrialSubscription).to receive(:save!).and_raise(StandardError)
        expect { trial_subscription.extend_trial(10) }.to raise_error(StandardError)
      end
    end
  end

  describe '#activate_trial' do
    before do
      @account.features.virtual_agent.destroy
    end

    it 'should activate trial and do a feature check for plan' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter]
      subscription.save(validate: false)
      @account.clear_subscription_from_cache
      trial_subscription.activate_trial
      expect(trial_subscription.status).to eq(trial_statuses[:active])
      expect(trial_subscription.ends_at.utc.to_date).to eq((Time.now.end_of_day.utc + ExplorePlan::TrialSubscription::TRIAL_PERIOD_LENGTH.days).to_date)
      expect(@account.features.virtual_agent?).to be_truthy
    end
  end

  describe '#cancelled' do
    context 'for cancelled trial' do
      it 'should return true' do
        trial_subscription = ExplorePlan::TrialSubscription.create(actor: @user, from_plan: sub_hash['Starter'], trial_plan: sub_hash['Enterprise'], ends_at: Time.now.utc + 2.days, status: trial_statuses[:cancelled])
        expect(trial_subscription.cancelled?).to eq(true)
      end
    end

    context 'for active trial' do
      it 'should return false' do
        expect(trial_subscription.cancelled?).to eq(false)
      end
    end
  end

  describe '#skip_validation' do
    context 'for waiting period trial subscription' do
      it 'should return true' do
        trial_subscription = ExplorePlan::TrialSubscription.new(actor: @user, from_plan: sub_hash['Starter'], trial_plan: sub_hash['Enterprise'], ends_at: Time.now.utc + 2.days, skip_validation_type: ExplorePlan::TrialSubscription::VALIDATION_TYPE[:waiting_period], status: trial_statuses[:active])
        expect(trial_subscription.skip_validation(:waiting_period)).to eq(true)
      end
    end

    context 'for non waiting period trial subscription' do
      it 'should return false' do
        trial_subscription = ExplorePlan::TrialSubscription.new(actor: @user, from_plan: sub_hash['Starter'], trial_plan: sub_hash['Enterprise'], ends_at: Time.now.utc + 2.days, status: trial_statuses[:active])
        expect(trial_subscription.skip_validation(:waiting_period)).to eq(false)
      end
    end
  end

  describe '#update_trial' do
    context 'if updates active THP' do
      before do
        @account.features.virtual_agent.destroy
      end

      after do
        @account.features.virtual_agent.create
      end

    end
  end

  describe '#days_left_until_next_trial' do
    context 'for active THP' do
      it 'should return 0' do
        expect(trial_subscription.days_left_until_next_trial).to eq(0)
      end
    end

    context 'for inactive/cancelled THP' do
      it 'should return days left' do
        cancelled_trial = ExplorePlan::TrialSubscription.new(trial_subscription.attributes.merge({status: trial_statuses[:cancelled], ends_at: Time.now.utc - 10.days}))
        expect(cancelled_trial.days_left_until_next_trial.to_s).to eq('80')
      end
    end

    context 'if trial is not active and ended back more than 90 days' do
      it 'should return 0' do
        trial_subscription = ExplorePlan::TrialSubscription.create(actor: @user, from_plan: sub_hash['Starter'], trial_plan: sub_hash['Enterprise'], ends_at: Time.now.utc - 91.days, status: trial_statuses[:inactive])
        expect(trial_subscription.days_left_until_next_trial).to eq(0)
      end
    end
  end

  describe '#update_try_higher_plan' do
    context 'On addons changed' do
      it 'should set result as addons_changed' do
        ts = ExplorePlan::TrialSubscription.new(trial_subscription.attributes.merge({from_plan: Account.current.subscription.plan_id})).dup
        ts.save
        ts.update_try_higher_plan(true)
        expect(ts.result).to eq(ExplorePlan::TrialSubscription::RESULTS[:addons_changed])
        expect(ts.status).not_to eq(trial_statuses[:inactive])
      end
    end

    context 'On Plan upgrade' do
      it 'should update status as inactive and result as upgraded' do
        trial_subscription.update_try_higher_plan(true)
        expect(trial_subscription.send(:plan_downgraded?, trial_subscription.from_plan, trial_subscription.trial_plan)).to eq(false)
        expect(trial_subscription.result_plan).to eq(Account.current.subscription.plan_id)
        expect(trial_subscription.status).to eq(trial_statuses[:inactive])
        expect(trial_subscription.result).to eq(ExplorePlan::TrialSubscription::RESULTS[:upgraded])
        expect(trial_subscription.ends_at.utc.to_date).to eq(Time.now.utc.to_date)
      end
    end

    context 'On Plan downgrade' do
      it 'should update status as inactive and result as downgraded' do
        allow_any_instance_of(ExplorePlan::TrialSubscription).to receive(:plan_downgraded?).and_return(true)
        trial_subscription.update_try_higher_plan(true)
        expect(trial_subscription.result_plan).to eq(Account.current.subscription.plan_id)
        expect(trial_subscription.status).to eq(trial_statuses[:inactive])
        expect(trial_subscription.result).to eq(ExplorePlan::TrialSubscription::RESULTS[:downgraded])
        expect(trial_subscription.ends_at.utc.to_date).to eq(Time.now.utc.to_date)
      end
    end

    context 'if features_updated flag is false' do
      before do
        @account.features.virtual_agent.destroy
      end

      after do
        @account.features.virtual_agent.create
      end

    end

    context 'If exception raised' do
      it 'should be handled' do
        allow_any_instance_of(ExplorePlan::TrialSubscription).to receive(:save!).and_raise(StandardError)
        expect(Rails.logger).to receive(:error).once
        expect(NewRelic::Agent).to receive(:notice_error).once
        trial_subscription.update_try_higher_plan(true)
      end
    end
  end
end
