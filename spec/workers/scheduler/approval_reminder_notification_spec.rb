# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Scheduler::ApprovalReminderNotification, type: :worker do
  include TicketHelper
  include UsersHelper
  include Itil::ApprovalsMicroserviceHelper
  include Itil::ChangeHelper

  let(:ticket) { create_ticket }

  it 'should send approval mail from content in s3 for ticket module' do
    content_json = JSON.generate({ 'subject' => 'Send approval email', 'content' => 'Mail body' })
    allow_any_instance_of(Itil::Approval).to receive(:approval_requested?).and_return(false)
    allow_any_instance_of(Itil::Approval).to receive(:approval_peer_responded?).and_return(false)
    allow(CloudAdapter::Storage).to receive(:read).and_return(content_json)
    FactoryBot.create(:service_request_approvals, user: @agent, member: add_new_user(@account), approvable_id: ticket.id)
    described_class.new.send(:send_notification_and_reschedule, ticket, Itil::EmailNotificationConstants::REMINDER_NOTIFICATION_BY_TYPE[:ticket], 1, {})
    job = Sidekiq::Worker.jobs.select { |job| job['class'].eql?('EmailDelivery') }
    expect(job.size >= 1)
    args = Psych.load(job[0]['args'][0]['performable']).args
    args[2].should include('Mail body')
  end

  context '#via_service' do
    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    def rpc_name
      :SendBulkReminder
    end

    it 'should send approval mail from content in s3 for ticket module # via approval service call' do
      # content_json = JSON.generate({ 'subject' => 'Send approval email', 'content' => 'Mail body' })
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      # allow_any_instance_of(Itil::Approval).to receive(:approval_requested?).and_return(false)
      # allow_any_instance_of(Itil::Approval).to receive(:approval_peer_responded?).and_return(false)
      # allow(CloudAdapter::Storage).to receive(:read).and_return(content_json)
      # FactoryBot.create(:service_request_approvals, user: @agent, member: add_new_user(@account), approvable_id: ticket.id)
      # mocked_response_hash = { success: true }
      # GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      expect_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_call_original
      described_class.new.send(:send_notification_and_reschedule, ticket, Itil::EmailNotificationConstants::REMINDER_NOTIFICATION_BY_TYPE[:ticket], 1, {})
    end
  end
end
