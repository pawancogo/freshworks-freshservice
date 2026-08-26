# frozen_string_literal: true

RSpec.describe ::Approval::Workflow::ApprovalGroupCreationHandler do
  include ::Ticket::TicketsTestHelper
  before_all do
    @account.make_current
  end

  before do
    allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
  end

  let(:act_on) { create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST)) }
  let(:va_action) { Object.new.extend(Va::Action) }
  let(:account) { @account }
  let(:workflow) { double('Workflow') }
  let(:rule) { double('Rule', workflow_id: 1, workflow: workflow) }
  let(:action_node) { double('Node', wf_node: 1) }

  context 'parallel_approvals' do
    it 'empty_approvers' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
      allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
      allow(rule).to receive(:set_action_change).and_return([{ approval_group_name: 'Default Approval Group' }])
      allow(va_action).to receive(:external_attr).and_return({rule: rule})
      allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:fetch_approvers_list).and_return([])
      va_action.send_approval_mail(act_on)
    end

    it 'inactive_users' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
      allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
      allow(rule).to receive(:set_action_change).and_return([{ approval_group_name: 'Default Approval Group' }])
      allow(va_action).to receive(:external_attr).and_return({rule: rule})
      allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:fetch_approvers_list).and_return([-1])
      va_action.send_approval_mail(act_on)
    end

    it 'valid_approvers' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
      allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
      allow(rule).to receive(:set_action_change).and_return([{ approval_group_name: 'Default Approval Group' }])
      unique_label = "test_event_#{Time.now.to_i}_#{rand(1000)}"
      event = Workflow::WorkflowEvent.new(workflow_id: 1, account_id: 1, wf_node: 1, label: unique_label, data: ({ performer: ({ type: "3" }), events: ({ name: "approval_status", value: "update" }) }))
      Workflow::WorkflowEvent.upsert(event.attributes.merge(created_at: Time.current, updated_at: Time.current))
      event = Workflow::WorkflowEvent.find_by(label: unique_label)
      external_attr = { rule: event, action_node: action_node }
      allow(va_action).to receive(:external_attr).and_return(external_attr)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:next_node).and_return(nil)
      allow(Workflow::WorkflowEvent).to receive(:workflow_id).and_return(1)
      allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:fetch_system_changes).and_return({})
      allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:fetch_approvers_list).and_return([1])
      va_action.send_approval_mail(act_on)
    end

    it 'should not resolve smail subject and body' do
      act_on.instance_variable_set(:@workflow_meta, {"65001" => {"result" => "approval-subject", "node_label_id" => "E1"}, "65002" => {"result" => "approval-body", "node_label_id" => "E2"}})
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", default_template: 0})
      allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
      allow(rule).to receive(:set_action_change).and_return([{ approval_group_name: 'Default Approval Group' }])
      unique_label = "test_event_#{Time.now.to_i}_#{rand(1000)}"
      event = Workflow::WorkflowEvent.new(workflow_id: 1, account_id: 1, wf_node: 1, label: unique_label, data: ({ performer: ({ type: "3" }), events: ({ name: "approval_status", value: "update" }) }))
      Workflow::WorkflowEvent.upsert(event.attributes.merge(created_at: Time.current, updated_at: Time.current))
      event = Workflow::WorkflowEvent.find_by(label: unique_label)
      external_attr = { rule: event, action_node: action_node }
      allow(va_action).to receive(:external_attr).and_return(external_attr)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:next_node).and_return(nil)
      allow(Workflow::WorkflowEvent).to receive(:workflow_id).and_return(1)
      allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:fetch_system_changes).and_return({})
      allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:fetch_approvers_list).and_return([1])
      va_action.send_approval_mail(act_on)
      expect(act_on.workflow_approval_info[:approval_groups].first[:email_subject]).eql?(nil)
      expect(act_on.workflow_approval_info[:approval_groups].first[:email_body]).eql?(nil)
      act_on.instance_variable_set(:@workflow_meta, {})
    end

    it 'should resolve smail subject and body' do
      act_on.instance_variable_set(:@workflow_meta, {"65001" => {"result" => "approval-subject", "node_label_id" => "E1"}, "65002" => {"result" => "approval-body", "node_label_id" => "E2"}})
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1", default_template: 1, email_subject: "Subject - {{E1.result}}", email_body: "<p>Body - {{E1.result}}</p>"})
      allow(va_action).to receive(:value).and_return([1, 2, -3, 0])
      allow(rule).to receive(:set_action_change).and_return([{ approval_group_name: 'Default Approval Group' }])
      unique_label = "test_event_#{Time.now.to_i}_#{rand(1000)}"
      event = Workflow::WorkflowEvent.new(workflow_id: 1, account_id: 1, wf_node: 1, label: unique_label, data: ({ performer: ({ type: "3" }), events: ({ name: "approval_status", value: "update" }) }))
      Workflow::WorkflowEvent.upsert(event.attributes.merge(created_at: Time.current, updated_at: Time.current))
      event = Workflow::WorkflowEvent.find_by(label: unique_label)
      external_attr = { rule: event, action_node: action_node }
      allow(va_action).to receive(:external_attr).and_return(external_attr)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:next_node).and_return(nil)
      allow(Workflow::WorkflowEvent).to receive(:workflow_id).and_return(1)
      allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:fetch_system_changes).and_return({})
      allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:fetch_approvers_list).and_return([1])
      va_action.send_approval_mail(act_on)
      evaluated_email_subject = 'Subject - approval-subject'
      evaluated_email_body = '<html><body><p>Body - approval-subject</p></body></html>'
      expect(act_on.workflow_approval_info[:approval_groups].first[:email_subject]).eql?(evaluated_email_subject)
      expect(act_on.workflow_approval_info[:approval_groups].first[:email_body]).eql?(evaluated_email_body)
      act_on.instance_variable_set(:@workflow_meta, {})
    end
  end

  context 'when account mode is msp', account_mode: :msp do
    context 'filter approvers based on workspace' do
      let(:workspace) { @account.workspaces.first }
      let(:user_with_workspace_access) { add_new_user(@account , {workspace_id: workspace.display_id}) }
      let(:user_without_workspace_access) { add_new_user(@account) }
      before do
        allow(va_action).to receive(:act_hash).and_return({name: "send_approval_mail", value: "1", email_from: "1"})
        allow(va_action).to receive(:external_attr).and_return({rule: rule})
        allow(rule).to receive(:set_action_change).and_return([{ approval_group_name: 'Default Approval Group' }])
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      end

      context 'when user belongs to workspace' do
        before do
          allow(va_action).to receive(:value).and_return([user_with_workspace_access.id])
          allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:fetch_approvers_list).and_return([user_with_workspace_access.id])
          allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:fetch_system_changes).and_return({})
          allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:fetch_wf_event_id).and_return(1)
          # Set up proper external_attr with action_node
          allow(va_action).to receive(:external_attr).and_return({
            rule: rule,
            action_node: action_node
          })
          allow(action_node).to receive(:wf_node).and_return(1)
          allow(rule).to receive(:next_node).with(1).and_return(nil)
        end

        it 'should send approval email when user belongs to workspace' do
          va_action.send_approval_mail(act_on)
          expect(act_on.workflow_approval_info[:approval_groups].first[:member_ids]).to eq([user_with_workspace_access.id])
        end
      end

      context 'when user does not belong to workspace' do
        before do
          allow(va_action).to receive(:value).and_return([user_without_workspace_access.id])
          allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:fetch_approvers_list).and_return([user_without_workspace_access.id])
          allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:filter_approvers_based_on_workspace).with([user_without_workspace_access.id]).and_return([])
          allow_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:notify_approvers_empty)
          # Set up proper external_attr with action_node
          allow(va_action).to receive(:external_attr).and_return({
            rule: rule,
            action_node: action_node
          })
          allow(action_node).to receive(:wf_node).and_return(1)
          allow(rule).to receive(:next_node).with(1).and_return(nil)
        end

        it 'should not send approval email when user does not belong to workspace' do
          expect_any_instance_of(Approval::Workflow::ApprovalGroupCreationHandler).to receive(:notify_approvers_empty)
          va_action.send_approval_mail(act_on)
        end
      end
    end
  end
end
