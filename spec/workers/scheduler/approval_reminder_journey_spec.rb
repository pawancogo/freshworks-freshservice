# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Scheduler::ApprovalReminderNotification, type: :worker do
  include TicketHelper
  include UsersHelper
  include Itil::ApprovalsMicroserviceHelper
  include Itil::ChangeHelper

  let(:ticket) { create_ticket }
  let(:worker) { described_class.new }

  describe '#send_notification_and_reschedule' do
    shared_examples 'enqueues ApprovalReminder' do
      it 'enqueues Scheduler::ApprovalReminder' do
        allow(worker).to receive(:notify_approval_members)
        allow(worker).to receive(:schedule_approval_args).and_return(
          method: :schedule_task, job_id: 'test_job_id', payload: {}, webhook_url: '', schedule_time: 1.hour.from_now.utc.iso8601
        )
        expect(SidekiqWorker).to receive(:enqueue).with(Scheduler::ApprovalReminder, hash_including(:method, :job_id, :payload, :webhook_url, :schedule_time))
        worker.send(:send_notification_and_reschedule, mod, notification_type, 1, options)
      end
    end

    context 'when mod is change (approval_module?)' do
      let(:mod) { create_change }
      let(:notification_type) { Itil::EmailNotificationConstants::REMINDER_NOTIFICATION_BY_TYPE[:change] }
      let(:options) { {} }

      before { allow(worker).to receive(:schedule_approval_args).and_return({}) }

      it 'calls notify_approval_members' do
        expect(worker).to receive(:notify_approval_members).with(mod)
        worker.send(:send_notification_and_reschedule, mod, notification_type, 1, options)
      end
    end

    context 'when mod is post_incident_report (approval_module?)' do
      let(:mod) { double('PostIncidentReport', class: double(name: 'Helpdesk::PostIncidentReport')) }
      let(:notification_type) { Itil::EmailNotificationConstants::REMINDER_NOTIFICATION_BY_TYPE[:postincidentreport] }
      let(:options) { {} }

      before { allow(worker).to receive(:schedule_approval_args).and_return({}) }

      it 'calls notify_approval_members' do
        expect(worker).to receive(:notify_approval_members).with(mod)
        worker.send(:send_notification_and_reschedule, mod, notification_type, 1, options)
      end
    end

    context 'when mod is journey_request_activity (approval_module?)' do
      let(:mod) { JourneyRequestActivity.new(id: 1, account_id: @account.id, title: 'JRA', journey_request_id: 100) }
      let(:notification_type) { Itil::EmailNotificationConstants::REMINDER_NOTIFICATION_BY_TYPE[:journeyrequestactivity] }
      let(:options) { {} }

      before { allow(worker).to receive(:schedule_approval_args).and_return({}) }

      it 'calls notify_approval_members' do
        expect(worker).to receive(:notify_approval_members).with(mod)
        worker.send(:send_notification_and_reschedule, mod, notification_type, 1, options)
      end
    end

    context 'when mod is onboarding/offboarding' do
      let(:mod) { double('OnboardingRequest', class: double(name: 'Onboarding::OnboardingRequest')) }
      let(:notification_type) { 1 }
      let(:options) { { actor_id: 123 } }

      before { allow(worker).to receive(:schedule_approval_args).and_return({}) }

      it 'calls mod.send_reminder with actor_id' do
        expect(mod).to receive(:send_reminder).with(123)
        worker.send(:send_reminder_notification, mod, options)
      end
    end

    context 'when mod is neither approval_module nor onboarding/offboarding' do
      let(:mod) { double('ContractRenewal', class: double(name: 'Cmdb::ContractRenewal')) }
      let(:options) { {} }

      before { allow(worker).to receive(:schedule_approval_args).and_return({}) }

      it 'calls mod.send_notification' do
        expect(mod).to receive(:send_notification)
        worker.send(:send_reminder_notification, mod, options)
      end
    end
  end

  describe '#approval_module?' do
    it 'returns true for change' do
      expect(worker.send(:approval_module?, create_change)).to be true
    end

    it 'returns true for JourneyRequestActivity' do
      mod = JourneyRequestActivity.new(id: 1, account_id: @account.id)
      expect(worker.send(:approval_module?, mod)).to be true
    end

    it 'returns false for onboarding request' do
      mod = double('OnboardingRequest', class: double(name: 'Onboarding::OnboardingRequest'))
      allow(worker).to receive(:demodulize).with(mod).and_return(:onboardingrequest)
      expect(worker.send(:approval_module?, mod)).to be false
    end
  end
end
