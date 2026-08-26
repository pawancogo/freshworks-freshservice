# frozen_string_literal: true
require 'spec_helper'

RSpec.describe WorkScheduleFeature do

  before(:each) do
    @account.features.work_schedule.destroy
    @account.clear_account_features_cache
    @account.reload
  end

  context '#create' do
    it 'should seed default workschedule id to default agents' do
      @account.features.work_schedule.create
      @account.reload
      allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)
      described_class.new.trigger_post_signup_callbacks
      expect(UpdateAllBatchPerform.jobs.count).to eq(2) # since two jobs are enqueued for update_agent_availability and push_to_central_v2
      expect(@account.users.technicians.first.work_schedule_id).to eql(@account.default_work_schedule.id)
    end

    it 'should seed default workschedule id to default agents but should not trigger agent_availability' do
      @account.features.work_schedule.create
      @account.reload
      allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(false)
      described_class.new.trigger_post_signup_callbacks
      expect(@account.users.technicians.first.work_schedule_id).to eql(@account.default_work_schedule.id)
    end

    it 'should seed default workschedule id to REQUESTER_FR_PM_LICENSE_USERS' do
      allow(BaseRedis).to receive(:smembers).and_return(@account.users.ids)
      @account.features.work_schedule.create
      described_class.new.trigger_post_signup_callbacks
      expect(@account.users.first.work_schedule_id).to eql(@account.default_work_schedule.id)
    end

    it 'should not seed default workschedule id to REQUESTER_FR_PM_LICENSE_USERS' do
      allow(BaseRedis).to receive(:smembers).and_return(nil)
      @account.features.work_schedule.create
      described_class.new.trigger_post_signup_callbacks
      expect(@account.users.first.work_schedule_id).to be(nil)
    end
  end
end
