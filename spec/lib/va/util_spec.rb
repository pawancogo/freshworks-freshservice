# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Va::Util do
  include ::Ticket::TicketsTestHelper
  before_all do
    ActsAsTenant.current_tenant = @account
  end

  context 'Parallel Approvals' do
    def get_workflow_approval_info
      {
        workflow_name: 'Ticket Automator',
        workflow_type: 14,
        approval_groups: [
          {
            member_ids: [1, 2],
            wf_event_id: 1,
            act_hash: {
              email_from: 'system@noreply.com',
              default_template: '1',
              group_name: 'Approval Group name',
              approval_type: 1,
              email_body: 'email body',
              email_subject: 'email subject',

            },
            auto_approvers: nil,
            approval_group_name: 'Default Approval Group'
          }
        ]
      }
    end

    it 'successfully creates approval groups in bulk' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      @ticket.workflow_approval_info = get_workflow_approval_info
      @ticket.approval_meta_info = {
        next_node: nil,
        workflow_id: 1
      }

      allow_any_instance_of(ApprovalSets::V2::Private::Client).to receive(:create_workflow_approval_sets).and_return({ success: true })
      util_object = Object.new.extend(Va::Util)
      wf_jid = SecureRandom.hex
      Current.wf_jid = wf_jid
      util_object.safe_send(:invoke_bulk_approval_group_creation, @ticket, wf_jid)
      redis_key = ::Itil::RedisKeys::WF_EXECUTION_LOCK % { account_id: Account.current.id, mod_type: @ticket.class.name.demodulize.downcase, mod_id: @ticket.display_id, wf_jid: wf_jid, event_id: 1 }
      expect(BaseRedis.get_key(redis_key)).not_to be_nil
    end

    it 'bulk approval group creation fails' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      @ticket.workflow_approval_info = get_workflow_approval_info
      @ticket.approval_meta_info = {
        next_node: nil,
        workflow_id: 1
      }

      error = GRPC::BadStatus.new(GRPC::Core::StatusCodes::UNAVAILABLE)
      response = Approvals::ResponseHandler.new(error, 2, true)
      allow(ApprovalSets::V2::Private::Client).to receive(:create_workflow_approval_sets).and_return(response)
      util_object = Object.new.extend(Va::Util)
      wf_jid = SecureRandom.hex
      Current.wf_jid = wf_jid
      expect { util_object.safe_send(:invoke_bulk_approval_group_creation, @ticket, wf_jid) }.to raise_error
    end

    it 'email_from and default_template and wf_event_id is nil' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      @ticket.workflow_approval_info = {
        workflow_name: 'Ticket Automator',
        workflow_type: 14,
        approval_groups: [
          {
            member_ids: [1, 2],
            wf_event_id: nil,
            act_hash: {
              email_from: nil,
              default_template: nil,
              group_name: 'Approval Group name',
              approval_type: 1,
              email_body: 'email body',
              email_subject: 'email subject',

            },
            auto_approvers: nil,
            approval_group_name: 'Default Approval Group'
          }
        ]
      }
      @ticket.approval_meta_info = {
        next_node: nil,
        workflow_id: 1
      }

      allow_any_instance_of(ApprovalSets::V2::Private::Client).to receive(:create_workflow_approval_sets).and_return({ success: true })
      util_object = Object.new.extend(Va::Util)
      wf_jid = SecureRandom.hex
      Current.wf_jid = wf_jid
      util_object.safe_send(:invoke_bulk_approval_group_creation, @ticket, wf_jid)
      redis_key = ::Itil::RedisKeys::WF_EXECUTION_LOCK % { account_id: Account.current.id, mod_type: @ticket.class.name.demodulize.downcase, mod_id: @ticket.display_id, wf_jid: wf_jid, event_id: nil }
      expect(BaseRedis.get_key(redis_key)).to be_nil
    end
  end

  context 'Parallel Approvals disabled' do
    it 'successfully creates approval groups in bulk' do
      @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      @ticket.workflow_approval_info = {
        workflow_name: 'Ticket Automator',
        workflow_type: 14,
        approval_groups: [
          {
            member_ids: [1, 2],
            wf_event_id: 1,
            act_hash: {
              email_from: 'system@noreply.com',
              default_template: '1',
              group_name: 'Approval Group name',
              approval_type: 1,
              email_body: 'email body',
              email_subject: 'email subject',

            },
            auto_approvers: nil,
            approval_group_name: 'Default Approval Group'
          }
        ]
      }
      @ticket.approval_meta_info = {
        next_node: nil,
        workflow_id: 1
      }

      allow_any_instance_of(ApprovalSets::V2::Private::Client).to receive(:create_workflow_approval_sets).and_return({ success: true })
      util_object = Object.new.extend(Va::Util)
      wf_jid = SecureRandom.hex
      Current.wf_jid = wf_jid
      util_object.safe_send(:invoke_bulk_approval_group_creation, @ticket, wf_jid)
      redis_key = ::Itil::RedisKeys::WF_EXECUTION_LOCK % { account_id: Account.current.id, mod_type: @ticket.class.name.demodulize.downcase, mod_id: @ticket.display_id, wf_jid: wf_jid, event_id: 1 }
      expect(BaseRedis.get_key(redis_key)).to be_nil
    end
  end
end
