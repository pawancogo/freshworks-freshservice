# frozen_string_literal: true
require 'spec_helper'

describe ScheduledTaskController do
  include TicketHelper
  include Cmdb::CmdbTestHelper
  include Catalog::ItemHelper
  include Itil::ChangeHelper
  include Itil::ApprovalHelper

  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  before_all do
    @account.features.itil_modules.create unless @account.features?(:itil_modules)
    @account.features.contract.create unless @account.features?(:contract)
  end

  describe "#approval_reminder" do

    it 'should not enqueue job if account not present' do
      put :approval_reminder, params: { account_id: '12345' }
      expect(response.body).to be_blank
    end

    %W(ticket change renewal).each_with_index do |module_type, pos|

      context "approval reminder request from existing account" do

        before_all do
          @current_time = Time.zone.now
          @account.make_current
          create_contract(current_data_attributes: {start_date: @current_time, end_date: @current_time + 1.year}, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
        end

        let(:module_object) do
          if module_type.eql?('renewal')
            create_renewal(start_date: @contract.current_data.end_date , end_date: @contract.current_data.end_date + 1.year )
            @contract.renewal
          else
            send("create_#{module_type}")
          end
        end

        it 'should not enqueue job if auth_key is invalid' do
          initial_size = Scheduler::ApprovalReminderNotification.jobs.count
          Sidekiq::Testing.fake! do
            put :approval_reminder, params: { account_id: @account.id, scheduled_task: { module_type: pos + 1, module_id: module_object.id } }
          end
          expect(Scheduler::ApprovalReminderNotification.jobs.count - initial_size).not_to eq(1)
        end

        it 'should enqueue job if feature present' do
          initial_size = Scheduler::ApprovalReminderNotification.jobs.count
          Sidekiq::Testing.fake! do
            put :approval_reminder, params: { account_id: @account.id, auth_key: JWT.encode({}, TaskSchedulerConfig['callback_secret'], 'HS256'), scheduled_task: { module_type: pos + 1, module_id: module_object.id } }
          end
          expect(Scheduler::ApprovalReminderNotification.jobs.count - initial_size).to eq(1)
        end

      end

    end

  end

  describe "#loaner_reminder" do

    it 'should not enqueue job if account not present' do
      put :loaner_reminder, params: { account_id: '12345' }
      expect(response.body).to be_blank
    end

    context "loaner reminder request from existing account" do

      let(:ticket) { create_service_request }

      it 'should not enqueue job if auth_key is invalid' do
        @account.make_current
        initial_size = Scheduler::LoanedSrReminderNotification.jobs.count
        Sidekiq::Testing.fake! do
          put :loaner_reminder, params: { account_id: @account.id, scheduled_task: { ticket_id: ticket.id, reminder: true } }
        end
        expect(Scheduler::LoanedSrReminderNotification.jobs.count - initial_size).not_to eq(1)
      end

      it 'should enqueue job if feature present' do
        initial_size = Scheduler::LoanedSrReminderNotification.jobs.count
        Sidekiq::Testing.fake! do
          put :loaner_reminder, params: { account_id: @account.id, auth_key: JWT.encode({}, TaskSchedulerConfig['callback_secret'], 'HS256'), scheduled_task: { ticket_id: '1', reminder: true } }
        end
        expect(Scheduler::LoanedSrReminderNotification.jobs.count - initial_size).to eq(1)
      end

    end

  end
  # should be mmoved back into respective action -- JC
  describe "#approval_reminder -- mail" do
    it 'should enqueue delayed job for approval reminder' do
      stub_request(:post, TaskSchedulerConfig["con_url"]).to_return(status: 200, body: "\"Accepted\"", headers: {})
      sr = create_service_request
      create_service_request_approval(approvable: sr)

      notification = Account.current.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::REMINDER_NOTIFICATION_BY_TYPE[:ticket])
      notification.options = {reminder: 24}
      notification.save
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Scheduler::ApprovalReminderNotification, { mod_id: sr.id, mod_type: "ticket" })
      end
      job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
      # Count two is for delegatee and member notification job
      expect(job.size == 2)
    end
  end
end
