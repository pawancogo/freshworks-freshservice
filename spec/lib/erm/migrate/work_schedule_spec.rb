# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Erm::Migrate::WorkSchedule do

  describe '.post_execute!' do
    let(:work_schedule) { FactoryBot.build(:work_schedule, account: @account) }

    it 'creates default workschedule if default workschedule is not available' do
      @account.default_work_schedule.delete
      @account.reload
      expect(@account.default_work_schedule).to be_nil
      expect(described_class.post_execute!).to be true
      @account.reload
      expect(@account.default_work_schedule).not_to be_nil
    end

    it 'sets WorkSchedule id to default if WorkSchedule is not assigned to all types of agents' do
      @account.all_users.technicians.each do |u|
        u.work_schedule_id = nil
        u.save
      end
      expect(described_class.post_execute!).to be true
      @account.reload
      expect(@account.all_deactivated_agents.first.user.work_schedule_id).to eql(@account.default_work_schedule.id)
      expect(@account.users.technicians.first.work_schedule_id).to eql(@account.default_work_schedule.id)
    end

    it 'does not set WorkSchedule id to default if WorkSchedule is assigned to users' do
      user = @account.all_users.technicians.first
      user.work_schedule_id = 2
      user.save!(validate: false)
      expect(described_class.post_execute!).to be true
      user.reload
      expect(user.work_schedule_id).to be(2)
    end
  end
end
