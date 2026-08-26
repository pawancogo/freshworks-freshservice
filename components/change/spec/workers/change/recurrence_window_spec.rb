# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('spec/support/itil/itil_module_helper.rb')
describe Change::RecurrenceWindow do
  include Itil::ChangeHelper
  include Change::ChangeWindowsTestHelper
  include WorkspaceTestHelper
  include Itil::ItilModuleHelper

  it { is_expected.to be_processed_in :change_window }
  before_all do
    @user = add_test_agent(@account).make_current
    OCCURRENCES = 4
  end
  describe '#perform for recurrence window' do
    describe 'create' do
      it 'should not create a recurrence window if the repeat_info is empty' do
        change_window = create_change_window
        count_before_create = @account.change_windows.count
        args = { window_id: change_window.id, user_id: @user.id, meta: '', operation: 'create' }
        Change::RecurrenceWindow.new.perform(args)
        expect(@account.change_windows.count).to eq(count_before_create)
      end
      it 'should create for esm enabled account' do
        Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
        @primary_ws.make_current
        # Fixed Monday in the same zone as RecurrenceWindow#current_time_zone (last_updated_by user).
        recurrence_tz = ActiveSupport::TimeZone[@user.time_zone] || Time.zone
        stable_start = recurrence_tz.local(2024, 1, 1, 10, 0, 0)
        change_window = create_change_window({
          workspace_id: @primary_ws.id,
          last_updated_by: @user.id,
          start_time: stable_start.strftime('%d-%m-%Y,%I:%M %p'),
          end_time: (stable_start + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'),
          additional_info: { "repeat_info": { "interval": 1, "frequency": 'weekly', "occurrence_count": OCCURRENCES + 1, "day_list": [1, 2, 3] } }
        })
        @account.change_windows.count
        args = { window_id: change_window.id, user_id: @user.id, meta: '', operation: 'create' }
        Change::RecurrenceWindow.new.perform(args)
        count_after_occurrence = @account.change_windows.count
        expect(count_after_occurrence).to eq(OCCURRENCES + 1)
      end
    end
    describe 'update' do
      it 'should update recurrence window' do
        first_change_window = create_change_window(additional_info: { "repeat_info": { "interval": 1, "frequency": 'weekly', "occurrence_count": OCCURRENCES, "day_list": [1, 2, 3] } })
        args = { window_id: first_change_window.id, user_id: @user.id, meta: '', operation: 'update' }
        second_change_window = create_change_window(change_event_id: @account.change_events.last.id)
        start_time = second_change_window.start_time
        Change::RecurrenceWindow.new.perform(args)
        expect(start_time).not_to eql(second_change_window.reload.start_time)
      end
      it 'should not update recurrence window for the windows that occur before it' do
        first_change_window = create_change_window(additional_info: { "repeat_info": { "interval": 1, "frequency": 'weekly', "occurrence_count": OCCURRENCES, "day_list": [1, 2, 3] } })
        args = { window_id: first_change_window.id, user_id: @user.id, meta: '', operation: 'update' }
        second_change_window = create_change_window(change_event_id: @account.change_events.last.id, start_time: (Time.now.utc - 10.minutes).strftime('%d-%m-%Y,%I:%M %p'))
        start_time = second_change_window.start_time
        Change::RecurrenceWindow.new.perform(args)
        expect(start_time).to eql(second_change_window.reload.start_time)
      end
    end
    describe 'delete' do
      it 'should delete recurrence window' do
        change_window = create_change_window(additional_info: { "repeat_info": { "interval": 1, "frequency": 'weekly', "occurrence_count": OCCURRENCES, "day_list": [1, 2, 3] } })
        args = { window_id: change_window.id, user_id: @user.id, meta: '', operation: 'delete' }
        associated_change_event = change_window.change_event
        Change::RecurrenceWindow.new.perform(args)
        expect(@account.change_windows.exists?(id: change_window.id)).not_to be_truthy
        expect(@account.change_events.exists?(associated_change_event.id)).not_to be_truthy
      end
      it 'should not delete event if other window is associated with it' do
        first_change_window = create_change_window(additional_info: { "repeat_info": { "interval": 1, "frequency": 'weekly', "occurrence_count": OCCURRENCES, "day_list": [1, 2, 3] } })
        args = { window_id: first_change_window.id, user_id: @user.id, meta: '', operation: 'delete' }
        second_change_window = create_change_window(change_event_id: @account.change_events.last.id, start_time: (Time.now.utc - 10.minutes).strftime('%d-%m-%Y,%I:%M %p'))
        second_change_window.start_time
        associated_change_event = first_change_window.change_event
        Change::RecurrenceWindow.new.perform(args)
        expect(@account.change_windows.exists?(id: first_change_window.id)).not_to be_truthy
        expect(@account.change_events.exists?(associated_change_event.id)).to be_truthy
      end
    end
    it 'should return account time zone' do
      @item = create_change_window
      recurrence_window = Change::RecurrenceWindow.new
      recurrence_window.instance_variable_set(:@item, @item)
      allow(@item).to receive(:last_updated_by).and_return(nil)
      result = recurrence_window.send(:current_time_zone)
      expect(result).to eq(Account.current.time_zone)
    end
  end
  describe '#perform for cab meeting' do
    describe 'create' do
      before(:each) do
        start_time = Time.now.utc + Itil::CabAgenda.const_get("#{'agenda_reminder'.upcase}_INTERVAL") + 1.day
        @change_window = create_change_window(start_time: start_time, reminder_info: { meeting_reminder: { subject: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph }, agenda_reminder: { meeting_id: Faker::Number.number(digits: 5), job_id: Faker::Number.number(digits: 5) } }, user_list: { "cab": '', "user": [@user.id] }, type: :cab_meeting, additional_info: { "repeat_info": { "interval": 1, "frequency": 'weekly', "occurrence_count": 1, "day_list": [1, 2, 3] } })
        @cab_meeting = cab_meeting_pattern(@change_window)
      end
      it 'should create cab meeting' do
        meta_properties = { 'send_email' => true }
        args = { window_id: @cab_meeting[:cab_meeting][:id], user_id: @user.id, meta: meta_properties, operation: 'create' }
        expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:cab_member_reminder, @change_window, [@user.email]).once
        Change::RecurrenceWindow.new.perform(args)
        job = Scheduler::KairosScheduler.jobs
        expect(job.first['args'][0]['method']).to eq('enque_job')
        expect(job.first['args'][0]['webhook_params']['reminder_type']).to eq('agenda_reminder')
        expect(@account.change_events.last.event_type).to eq(Itil::ChangeEvent::EVENT_TYPES_ID_TO_VAL.invert[:cab_meeting])
      end
      it 'should create cab meeting and not send email' do
        args = { window_id: @cab_meeting[:cab_meeting][:id], user_id: @user.id, meta: '', operation: 'create' }
        Change::RecurrenceWindow.new.perform(args)
        expect(Itil::Notifier).not_to receive(:send_with_sidekiq)
        expect(@account.change_events.last.event_type).to eq(Itil::ChangeEvent::EVENT_TYPES_ID_TO_VAL.invert[:cab_meeting])
      end
    end
    describe 'update with job_id ' do
      before(:each) do
        @change_window = create_change_window(reminder_info: { meeting_reminder: { subject: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph }, agenda_reminder: { meeting_id: Faker::Number.number(digits: 5), job_id: Faker::Number.number(digits: 5) } }, user_list: { "cab": '', "user": [@user.id] }, type: :cab_meeting, additional_info: { "repeat_info": { "interval": 1, "frequency": 'weekly', "occurrence_count": 1, "day_list": [1, 2, 3] } })
        @cab_meeting = cab_meeting_pattern(@change_window)
        @meta_properties = { 'start_date_changed' => true, 'send_email' => true, 'update_type' => 'curr_event' }
        @args = { window_id: @cab_meeting[:cab_meeting][:id], user_id: @user.id, meta: @meta_properties, operation: 'update' }
        Sidekiq::Worker.clear_all
      end
      it 'should update cab meeting' do
        job = double(display_id: Faker::Number.number(digits: 4))
        allow_any_instance_of(Sidekiq::ScheduledSet).to receive(:find_job).and_return(job)
        allow(job).to receive(:delete).and_return(any_args)
        Change::RecurrenceWindow.new.perform(@args)
      end
      it 'should update cab meeting' do
        Change::RecurrenceWindow.new.perform(@args)
        job = Scheduler::KairosScheduler.jobs
        expect(job.first['class']).to eq('Scheduler::KairosScheduler')
        expect(job.first['args'][0]['method']).to eq('deque_job')
      end
      it 'should not update cab meeting when start_date_changed is false and should not send email ' do
        meta_properties = { 'start_date_changed' => false, 'send_email' => false, 'update_type' => 'curr_event' }
        args = { window_id: @cab_meeting[:cab_meeting][:id], user_id: @user.id, meta: meta_properties, operation: 'update' }
        Change::RecurrenceWindow.new.perform(args)
        job = Scheduler::KairosScheduler.jobs
        expect(job).to eq([])
      end
    end
    it 'should update cab meeting without job id' do
      Sidekiq::Worker.clear_all
      change_window = create_change_window(user_list: { "cab": '', "user": [@user.id] }, type: :cab_meeting, additional_info: { "repeat_info": { "interval": 1, "frequency": 'weekly', "occurrence_count": 1, "day_list": [1, 2, 3] } })
      cab_meeting = cab_meeting_pattern(change_window)
      meta_properties = { 'start_date_changed' => true, 'send_email' => true, 'update_type' => 'curr_event' }
      args = { window_id: cab_meeting[:cab_meeting][:id], user_id: @user.id, meta: meta_properties, operation: 'update' }
      Change::RecurrenceWindow.new.perform(args)
      job = Scheduler::KairosScheduler.jobs
      expect(job.first['class']).to eq('Scheduler::KairosScheduler')
      expect(job.first['args'][0]['method']).to eq('deque_job')
    end
    describe '#get_attendees_email' do
      before(:each) do
        @cab = create_itil_cab
        @cab_user = add_test_agent(Account.current)
        @change_window = create_change_window(user_list: { "cab": @cab.id, "user": [@user.id] }, type: :cab_meeting, additional_info: { "repeat_info": { "interval": 1, "frequency": 'weekly', "occurrence_count": 1, "day_list": [1, 2, 3] } })
      end
      it 'should list email of users and cab agents' do
        @cab.populate_agents(agent_list: "#{@account.users.collect(&:id).join(',')}")
        change_window = create_change_window(user_list: { "cab": @cab.id, "user": [@user.id] }, type: :cab_meeting, additional_info: { "repeat_info": { "interval": 1, "frequency": 'weekly', "occurrence_count": 1, "day_list": [1, 2, 3] } })
        email_list = Change::RecurrenceWindow.new.send(:get_attendees_email, change_window)
        expect(email_list[1]).to eq(@account.users.first.email) # can't we check @user.email is present?
      end
      it 'should list email of users if cab has no agents' do
        email_list = Change::RecurrenceWindow.new.send(:get_attendees_email, @change_window)
        expect(email_list).to eq([@user.email])
      end
      it 'should list email of users' do
        email_list = Change::RecurrenceWindow.new.send(:get_attendees_email, @change_window)
        expect(email_list).to eq([@user.email])
      end
      it 'should list email without user list' do
        change_window = create_change_window(type: :cab_meeting, additional_info: { "repeat_info": { "interval": 1, "frequency": 'weekly', "occurrence_count": 1, "day_list": [1, 2, 3] } })
        email_list = Change::RecurrenceWindow.new.send(:get_attendees_email, change_window)
        expect(email_list).to eq(nil)
      end
    end
    it 'should copy reminder info' do
      change_window = create_change_window(user_list: { "cab": '', "user": [@user.id] }, type: :cab_meeting, additional_info: { "repeat_info": { "interval": 1, "frequency": 'weekly', "occurrence_count": 1, "day_list": [1, 2, 3] } })
      updated_events = { reminder_info: { meeting_reminder: '', agenda_reminder: '' } }
      Change::RecurrenceWindow.new.send(:copy_reminder_info, change_window.change_event, updated_events)
      expect(updated_events[:reminder_info][Itil::CabAgenda::MEETING_REMINDER.to_sym]).to eq(change_window.change_event.reminder_info[Itil::CabAgenda::MEETING_REMINDER])
      expect(updated_events[:reminder_info][Itil::CabAgenda::AGENDA_REMINDER.to_sym]).to eq(change_window.change_event.reminder_info[Itil::CabAgenda::AGENDA_REMINDER]) # can we check for value - Itil::CabAgenda::AGENDA_REMINDER
    end
  end
end
