# frozen_string_literal: true
require 'spec_helper'

RSpec.describe MergeRequesters do
  include Itil::ApprovalHelper
  include ::Ticket::TicketsTestHelper
  include Itil::ApprovalsMicroserviceHelper

  let(:worker) { MergeRequesters.new }

  def create_approval(params)
    parameters = {
      approvable_id: params[:approvable_id] || create_ticket(ticket_type: TicketConstants::SERVICE_REQUEST).id,
      member_id: params[:member_id], deleted: false, approval_status: ((params[:status] || Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])), approvable_type: ((params[:approvable_type] || 'Helpdesk::Ticket')), approval_type: ((params[:approval_type] || 1))
    }
    FactoryBot.create(:itil_approvals, parameters)
  end

  def merge_user(child_user, parent_user)
    child_user.parent_id = parent_user.id
    child_user.deleted = true
    child_user.email = nil
    child_user.save
  end

  describe '#perform' do
    context 'Approvals service disabled' do
      it 'Should merge requesters and remove the corresponding approvals' do
        ticket = create_ticket
        parent_user = add_new_user(@account)
        child_user1 = add_new_user(@account)
        child_user2 = add_new_user(@account)
        create_approval(approvable_id: ticket.id, member_id: parent_user.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        create_approval(approvable_id: ticket.id, member_id: child_user1.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        create_approval(approvable_id: ticket.id, member_id: child_user2.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        target_users_emails = [child_user1.email, child_user2.email]
        merge_user(child_user1, parent_user)
        merge_user(child_user2, parent_user)
        worker.perform(account_id: Account.current.id, parent: parent_user.id, children: [child_user1.id, child_user2.id], child_user_emails: target_users_emails)
      end

      it 'Should merge requesters and update the corresponding approvals' do
        ticket = create_ticket
        parent_user = add_new_user(@account)
        child_user1 = add_new_user(@account)
        child_user2 = add_new_user(@account)
        create_approval(approvable_id: ticket.id, member_id: child_user1.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        create_approval(approvable_id: ticket.id, member_id: child_user2.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        target_users_emails = [child_user1.email, child_user2.email]
        merge_user(child_user1, parent_user)
        merge_user(child_user2, parent_user)
        worker.perform(account_id: Account.current.id, parent: parent_user.id, children: [child_user1.id, child_user2.id], child_user_emails: target_users_emails)
      end
    end

    context 'Approvals service enabled' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      end

      def client_type
        Approvals::V1::Private::Client
      end

      def service_name
        :Private
      end

      def rpc_name
        :MergeUserApprovals
      end

      it 'Should merge requesters and remove the corresponding approvals' do
        parent_user = add_new_user(@account)
        child_user1 = add_new_user(@account)
        child_user2 = add_new_user(@account)
        target_users_emails = [child_user1.email, child_user2.email]
        merge_user(child_user1, parent_user)
        merge_user(child_user2, parent_user)
        mocked_response_hash = multi_status_response(response: true)
        GrpcMock.stub_request(rpc_endpoint).to_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
        worker.perform(account_id: Account.current.id, parent: parent_user.id, children: [child_user1.id, child_user2.id], child_user_emails: target_users_emails)
      end
    end

    it 'Should merge requesters and update the corresponding tags' do
      parent_user = add_new_user(@account)
      child_user1 = add_new_user(@account)
      child_user2 = add_new_user(@account)
      child_user1.tags.create(name: "TagA - #{Faker::Name.name}", account_id: @account.id)
      child_user2.tags.create(name: "TagA - #{Faker::Name.name}", account_id: @account.id)
      target_users_emails = [child_user1.email, child_user2.email]
      merge_user(child_user1, parent_user)
      merge_user(child_user2, parent_user)
      worker.perform(account_id: Account.current.id, parent: parent_user.id, children: [child_user1.id, child_user2.id], child_user_emails: target_users_emails)
    end
  end
end
