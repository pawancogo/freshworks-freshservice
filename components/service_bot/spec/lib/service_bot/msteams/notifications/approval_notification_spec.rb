# frozen_string_literal: true
require 'spec_helper'
require_relative './approval_notification_expected_payload_helper.rb'
require_relative './../../experience_handler/msteams/approval/approval_helpdesk_ticket_helper.rb'

RSpec.describe ServiceBot::Msteams::Notifications::ApprovalNotification do
  include ApprovalNotificationExpectedPayloadHelper
  include ApprovalHelpdeskTicketHelper
  include RolesHelper

  before_all do
    manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets reply_ticket view_admin create_changes edit_changes))
    @agent = add_test_agent(@account, role: manage_user_role.id)
    @account.main_portal_from_cache.make_current
  end

  describe '#approval_notification' do
    context 'when ticket type is Helpdesk::Ticket' do

      context 'when context enhancement in ticket view is enabled' do
        context 'when ticket available for agent' do
          it 'sends approval card with custom_fields' do
            stub_context_enhancement_feature
            @agent.make_current
            expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
            allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
            allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
            allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return('https://sample.png')
            approval = create_approval_with_custom_fields
            approver = Account.current.users.find_by(id: approval.member_id)
            send_notification = ServiceBot::Msteams::Notifications::ApprovalNotification.new(params: { approval: approval, approver: approver })
            expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :approval_notification_response_helpdesk_ticket_with_custom_fields, approval: approval}))
            send_notification.call
            unstub_context_enhancement_feature
          end
        end

        context 'when ticket available for requester' do
          it 'sends approval card with custom_fields' do
            stub_context_enhancement_feature
            @requester = add_new_user(@account, { active: true }).make_current
            expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
            allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
            allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
            allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return('https://sample.png')
            approval = create_approval_with_custom_fields
            approver = Account.current.users.find_by(id: approval.member_id)
            send_notification = ServiceBot::Msteams::Notifications::ApprovalNotification.new(params: { approval: approval, approver: approver })
            expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :approval_notification_response_helpdesk_ticket_with_custom_fields_for_requester, approval: approval}))
            send_notification.call
            unstub_context_enhancement_feature
          end
        end
      end

      context 'when context enhancement in ticket view is disabled' do
        context 'when ticket available for agent' do
          it 'sends approval card' do
            unstub_context_enhancement_feature
            @agent.make_current
            expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
            allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
            current_approval = create_approval_for_helpdesk_ticket
            approver = Account.current.users.find_by(id: current_approval.member_id)
            send_notification = ServiceBot::Msteams::Notifications::ApprovalNotification.new(params: { approval: current_approval, approver: approver })
            expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :approval_notification_response_helpdesk_ticket, approval: current_approval }))
            send_notification.call
          end
        end

        context 'when ticket available for requester' do
          it 'sends approval card' do
            unstub_context_enhancement_feature
            @requester = add_new_user(@account, { active: true }).make_current
            expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
            allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
            current_approval = create_approval_for_helpdesk_ticket
            approver = Account.current.users.find_by(id: current_approval.member_id)
            send_notification = ServiceBot::Msteams::Notifications::ApprovalNotification.new(params: { approval: current_approval, approver: approver })
            expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :approval_notification_response_helpdesk_ticket_for_requester, approval: current_approval }))
            send_notification.call
          end
        end
      end
    end

    context 'when ticket type is Itil::Change' do
      context 'when ticket is contains planned start date, planned end date' do
        it 'sends approval card with planned dates' do
          @agent.make_current
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
          allow(@agent).to receive(:has_change_permission?).and_return(true)
          current_approval = create_approval_for_itil_change(planned_start_date: Time.now.utc, planned_end_date: Time.now.utc)
          approver = Account.current.users.find_by(id: current_approval.member_id)
          send_notification = ServiceBot::Msteams::Notifications::ApprovalNotification.new(params: { approval: current_approval, approver: approver })
          expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :approval_notification_response_itil_change, approval: current_approval }))
          send_notification.call
        end
      end

      context 'when ticket does not contain planned start date, planned end date' do
        it 'sends approval card without planned dates' do
          @agent.make_current
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
          allow(@agent).to receive(:has_change_permission?).and_return(true)
          current_approval = create_approval_for_itil_change
          approver = Account.current.users.find_by(id: current_approval.member_id)
          send_notification = ServiceBot::Msteams::Notifications::ApprovalNotification.new(params: { approval: current_approval, approver: approver })
          expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :approval_notification_response_itil_change_without_planned_date, approval: current_approval }))
          send_notification.call
        end
      end

      context 'when ticket does not contain planned start date, planned end date' do
        it 'sends approval card without planned dates for requester' do
          @requester = add_new_user(@account, { active: true }).make_current
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once

          current_approval = create_approval_for_itil_change
          approver = Account.current.users.find_by(id: current_approval.member_id)
          send_notification = ServiceBot::Msteams::Notifications::ApprovalNotification.new(params: { approval: current_approval, approver: approver })
          expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :itil_change_without_planned_date_requester, approval: current_approval }))
          send_notification.call
        end
      end
    end

    context 'when context enhancements flag phase 2 flag is enabled' do

      context 'when ticket type is Helpdesk::Ticket and no catalog item is added' do
        it 'sends approval card with all default fields' do
          stub_context_enhancement_feature
          stub_context_enhancement_phase2_feature
          @agent.make_current
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
          allow_any_instance_of(ServiceBot::Slack::UserInfo).to receive(:call).and_return({ user_handle: "@test_user" })
          allow_any_instance_of(Itil::Approval).to receive(:public_url).and_return("https://localhost.freshgenie.com/public/approvals/token?value=dummy")
          allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return('https://sample.png')
          approval = create_approval_for_incident_ticket
          approver = Account.current.users.find_by(id: approval.member_id)
          send_notification = ServiceBot::Msteams::Notifications::ApprovalNotification.new(params: { approval: approval, approver: approver })
          expect(send_notification.send(:payload)).to eq(expected_payload(params: { response_type: :approval_for_incident_ticket_response, approval: approval}))
          send_notification.call
        end
      end
    end

  end

  private

  def stub_context_enhancement_feature
    allow_any_instance_of(Account).to receive(:context_enhancement_in_ticket_view?).and_return(true)
  end

  def unstub_context_enhancement_feature
    allow_any_instance_of(Account).to receive(:context_enhancement_in_ticket_view?).and_return(false)
  end

  def stub_context_enhancement_phase2_feature
    allow_any_instance_of(Account).to receive(:context_enhancement_in_ticket_view_phase2?).and_return(true)
  end
end
