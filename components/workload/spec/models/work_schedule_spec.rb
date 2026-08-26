# frozen_string_literal: true
require 'spec_helper'

RSpec.describe WorkSchedule, type: :model do
  let(:business_calendar) { FactoryBot.build_stubbed(:business_calendars, account: @account) }
  let(:default_work_schedule) { @account.work_schedules.default.first }
  let(:user) { FactoryBot.build_stubbed(:user, account: @account, work_schedule: work_schedule) }

  before do
    allow(Account).to receive(:current).and_return(@account)
  end

  context 'custom validations' do
    describe '#validate_business_calendar?' do
      let(:work_schedule) { FactoryBot.build(:work_schedule, account: @account) }

      context 'when the business calendar is valid' do
        it 'does not add errors' do
          allow(account.business_calendar).to receive(:find_by).and_return(business_calendar)
          work_schedule.business_calendar_id = business_calendar.id
          expect(work_schedule.save).to be_truthy
          expect(work_schedule.errors).to be_empty
        end
      end

      context 'when the business calendar is invalid' do
        it 'adds an error when saving' do
          work_schedule.business_calendar_id = nil
          expect(work_schedule.save).to be_falsey
          expect(work_schedule.errors.full_messages).to be_present
        end
      end
    end

    describe '#restrict_default_work_schedule' do
      context 'when attempting to update the default work schedule' do
        it 'does not allow updates' do
          default_work_schedule.update(name: 'New Schedule Name')
          expect(default_work_schedule.errors.full_messages).to be_present
        end
      end
    end

    describe '#before_destroy_restrict_default_work_schedule' do
      context 'when attempting to destroy the default work schedule' do
        it 'throws an error and prevents destruction' do
          expect { default_work_schedule.destroy }.not_to change { WorkSchedule.count }
          expect(default_work_schedule.errors.full_messages).to be_present
        end
      end
    end
  end

  describe 'callbacks' do
    let(:work_schedule) { FactoryBot.create(:work_schedule, account: @account, business_calendar_id: 1) }

    describe 'after_commit :handled_members_update' do
      context 'when there are added_members' do
        it 'calls #add_members_to_work_schedule after saving' do
          expect(account.all_users).to receive(:update_all_in_batches).with(
            { work_schedule_id: work_schedule.id },
            { id: [1, 2, 3] },
            work_schedule.send(:update_batch_agent_options)
          )
          work_schedule.update(added_members: [1, 2, 3])
        end
      end

      context 'when there are removed_members' do
        it 'calls #remove_members_from_work_schedule after saving' do
          expect(account.all_users).to receive(:update_all_in_batches).with(
            { work_schedule_id: default_work_schedule.id },
            { id: [1, 2, 3] },
            work_schedule.send(:update_batch_agent_options)
          )
          work_schedule.update(removed_members: [1, 2, 3])
        end
      end
    end

    describe 'after_commit :move_users_to_default on destroy' do
      it 'moves users to the default work schedule' do
        expect(account.all_users).to receive(:update_all_in_batches).with(
          { work_schedule_id: default_work_schedule.id },
          { work_schedule_id: work_schedule.id },
          work_schedule.send(:update_batch_agent_options)
        )
        work_schedule.destroy
      end
    end
  end

  describe '#sync_associated_agents_to_central' do
    let(:work_schedule) { FactoryBot.build(:work_schedule, account: @account) }
    let(:sync_service_instance) { instance_double('Workschedule::SyncAgentsToCentral', call: true) }

    before do
      allow(Workschedule::SyncAgentsToCentral).to receive(:new).and_return(sync_service_instance)
    end

    it 'calls the SyncAgentsToCentral service with the work_schedule' do
      work_schedule.sync_associated_agents_to_central
      expect(sync_service_instance).to have_received(:call)
      expect(Workschedule::SyncAgentsToCentral).to have_received(:new).with(work_schedule: work_schedule)
    end
  end

  describe '#trigger_callbacks' do
    let(:work_schedule) { FactoryBot.build(:work_schedule, account: @account) }
    let(:timescore_updater_instance) { instance_double('Workschedule::CalendarTimescoreUpdater', call: true) }

    before do
      allow(Workschedule::CalendarTimescoreUpdater).to receive(:new).and_return(timescore_updater_instance)
    end

    it 'calls the SyncAgentsToCentral service with the work_schedule' do
      work_schedule.trigger_callbacks
      expect(timescore_updater_instance).to have_received(:call)
      expect(Workschedule::CalendarTimescoreUpdater).to have_received(:new).with(work_schedule: work_schedule, action: :update)
    end
  end

  describe '#after_commit_callbacks' do
    let(:business_calendar1) { FactoryBot.create(:business_calendars, account: @account) }

    before do
      allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)
      @work_schedule = FactoryBot.create(:work_schedule, account: @account, business_calendar_id: 1)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    context 'when there are added_members' do
      it 'updates agents availability' do
        @work_schedule.update(added_members: [1, 2, 3])
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::BusinessHour::UpdateAgentsAvailability,
          { business_calendar_id: @work_schedule.business_calendar_id }
        )
      end
    end

    context 'when there are removed_members' do
      it 'updates agents availability' do
        @work_schedule.update(removed_members: [1])
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::BusinessHour::UpdateAgentsAvailability,
          { business_calendar_id: @account.default_business_calendar.id }
        )
      end
    end

    context 'when work_schedule is created' do
      it 'updates agents availability and sync calendar timescores' do
        allow(Workschedule::CalendarTimescoreUpdater).to receive(:new).and_call_original
        allow(Workschedule::SyncAgentsToCentral).to receive(:new).and_call_original

        work_schedule = FactoryBot.create(:work_schedule, account: @account, business_calendar_id: business_calendar1.id)

        expect(Workschedule::CalendarTimescoreUpdater).to have_received(:new).with(
          work_schedule: work_schedule, action: :create
        )
        expect(Workschedule::SyncAgentsToCentral).to have_received(:new).with(work_schedule: work_schedule)
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::BusinessHour::UpdateAgentsAvailability,
          { business_calendar_id: business_calendar1.id }
        )
      end
    end

    context 'when business_calendar is updated' do
      it 'updates agents availability and sync calendar timescores' do
        expect(Workschedule::CalendarTimescoreUpdater).to receive(:new).with(
          work_schedule: @work_schedule, action: :update
        ).and_call_original
        expect(Workschedule::SyncAgentsToCentral).to receive(:new).with(work_schedule: @work_schedule).and_call_original
        @work_schedule.reload.update(business_calendar_id: business_calendar1.id)
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::BusinessHour::UpdateAgentsAvailability,
          { business_calendar_id: business_calendar1.id }
        )
      end
    end

    context 'when work_schedule is destroyed' do
      it 'updates agents availability and sync calendar timescores' do
        expect(Workschedule::CalendarTimescoreUpdater).to receive(:new).with(
          work_schedule: @work_schedule, action: :destroy
        ).and_call_original
        @work_schedule.reload.destroy!
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::BusinessHour::UpdateAgentsAvailability,
          { business_calendar_id: @account.default_business_calendar.id }
        )
      end
    end
  end
end
