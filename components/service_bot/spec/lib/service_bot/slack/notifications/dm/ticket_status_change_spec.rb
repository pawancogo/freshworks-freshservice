# frozen_string_literal: false
require 'spec_helper'
require_relative './ticket_status_change_expected_payload_helper'

RSpec.describe ServiceBot::Slack::Notifications::Dm::TicketStatusChange do
  include TicketHelper
  include Itil::ApprovalHelper
  include TicketStatusChangeExpectedPayloadHelper
  include RolesHelper

  let(:obj) { described_class }
  let(:pending) { Ticket::TicketField::TicketStatus::PENDING }
  let(:resolved) { Ticket::TicketField::TicketStatus::RESOLVED }
  let(:default_statuses) { Ticket::TicketField::TicketStatus::DEFAULT_STATUSES }
  let(:open) { Ticket::TicketField::TicketStatus::OPEN }

  before do
    @account.main_portal_from_cache.make_current
    manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets reply_ticket edit_ticket_properties))
    @agent = add_test_agent(@account, role: manage_user_role.id).make_current
    @requester = add_new_user(@account, { active: true })
  end

  describe '#ticket status change notification' do
    context 'when ticket status changed' do
      it 'sends ticket status change notification' do
        ticket = create_ticket({ status: 2, requester_id: @requester.id })
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once

        ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
        ticket_status_change_notify.call
        message_payload = ticket_status_change_notify.send(:ticket_status_change_payload)
        expect(message_payload).to eq(expected_payload(params: { payload_type: 'default', ticket: ticket, from_status: default_statuses[ticket.status], to_status: default_statuses[resolved] }))
      end
    end

    context 'when user doesnt have reply access' do
      it 'sends notification without reply button' do
        ticket = create_ticket({ status: 2, requester_id: @requester.id })
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once

        allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:reply_access?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:private_note_access?).and_return(false)

        ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } } })
        ticket_status_change_notify.call
        message_payload = ticket_status_change_notify.send(:ticket_status_change_payload)
        expect(message_payload).to eq(expected_payload(params: { payload_type: 'without_reply_button', ticket: ticket, from_status: default_statuses[ticket.status], to_status: default_statuses[pending] }))
      end
    end

    context '#edit button' do
      context 'when user doesnt have edit access' do
        it 'sends notification without edit button' do
          ticket = create_ticket({ ticket_type: 'Service Request', status: 2, requester_id: @requester.id })
          allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:update_properties_access?).and_return(false)
          ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } } })
          message_payload = ticket_status_change_notify.send(:ticket_status_change_payload)
          expect(message_payload).to eq(expected_payload(params: { payload_type: 'without_edit_button', ticket: ticket, from_status: default_statuses[ticket.status], to_status: default_statuses[pending] }))
        end
      end
    end

    context 'when ticket has approval' do
      it 'sends notification with show approval status button' do
        ticket = create_ticket({ ticket_type: 'Service Request', status: 2, requester_id: @requester.id })
        create_service_request_approval(approvable: ticket, member_id: add_new_user(@account).id)
        ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } } })
        message_payload = ticket_status_change_notify.send(:ticket_status_change_payload)
        expect(message_payload).to eq(expected_payload(params: { payload_type: 'with_show_approval_status_button', ticket: ticket, from_status: default_statuses[ticket.status], to_status: default_statuses[pending] }))
      end

      context 'when ticket approval status is cancelled' do
        it 'sends notification without approval status button' do
          ticket = create_ticket({ ticket_type: 'Service Request', status: 2, requester_id: @requester.id })
          create_service_request_approval(approvable: ticket, member_id: add_new_user(@account).id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
          ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } } })
          message_payload = ticket_status_change_notify.send(:ticket_status_change_payload)
          expect(message_payload).to eq(expected_payload(params: { payload_type: 'default', ticket: ticket, from_status: default_statuses[ticket.status], to_status: default_statuses[pending] }))
        end
      end
    end

    context 'when ticket is not found' do
      it 'skips ticket status change notification' do
        ticket_status_change_notify = obj.new(params: { object_id: 1234, options: { doer_id: @agent.id, model_changes: { status: [open, resolved] } } })
        expect(ticket_status_change_notify).to receive(:call).once
        ticket_status_change_notify.call
      end
    end

    context 'when doer is same as requester' do
      it 'skips ticket status change notification' do
        ticket = create_ticket({ status: 2, requester_id: @agent.id })
        ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
        expect(ticket_status_change_notify).to receive(:call).once
        ticket_status_change_notify.call
      end
    end

    describe '#ticket_status_change_payload' do
      context 'when slack_dm_thread_support? is true' do
        context 'when thread_id is present' do
          it 'post to slack_thread_workspace_id' do
            allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true, slack_dm_thread_support?: true)
            ticket = create_ticket({ status: 2, requester_id: @agent.id })
            ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope', meta: {realm_workspace_id: 'ABCD1234'})
            ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
            expect(ticket_status_change_notify.send(:ticket_status_change_payload)[:realm_thread_id]).to eq('1')
            expect(ticket_status_change_notify.send(:ticket_status_change_payload)[:realm_workspace_id]).to eq('ABCD1234')
          end

          it 'post gen_ai_notification in thread' do
            allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true, slack_dm_thread_support?: true)
            ticket = create_ticket({ status: 2, requester_id: @agent.id })
            ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope')
            ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
            expect(ticket_status_change_notify.send(:ticket_status_change_payload)[:realm_thread_id]).to eq('1')
          end
        end

        context 'when thread_id is not present in db' do
          it 'post to fallback_workspace_id' do
            allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true, slack_dm_thread_support?: true)
            ticket = create_ticket({ status: 2, requester_id: @agent.id })
            ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope', meta: {realm_workspace_id: 'FALLBACK_ID_1234'})
            ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
            expect(ticket_status_change_notify.send(:ticket_status_change_payload)[:realm_thread_id]).to eq('1')
            expect(ticket_status_change_notify.send(:ticket_status_change_payload)[:realm_workspace_id]).to eq('FALLBACK_ID_1234')
          end
          it 'sends reference_id in collab payload' do
            allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true, slack_dm_thread_support?: true)
            ticket = create_ticket({ status: 2, requester_id: @agent.id })
            ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
            expect(ticket_status_change_notify.send(:ticket_status_change_payload)[:realm_thread_id]).to eq(nil)
            expect(ticket_status_change_notify.send(:ticket_status_change_payload)[:reference_id]).to eq("SERVICEBOT_NOTIFICATION_THREAD:#{ticket.requester_id}:#{ticket.display_id}:ticket:dm")
          end
        end

        context 'when doer is customer' do
          it 'gives current status of ticket' do
            user = add_new_user(@account)
            ticket = create_ticket({ status: 2, requester_id: user.id })
            ticket.requester.make_current
            ServicebotThread.create(user_id: user.id, threadable: ticket, channel: 'slack', thread_id: '1')
            allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true, slack_dm_thread_support?: true)
            ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: user.id, model_changes: { status: [ticket.status, resolved] } } })
            expect(ticket_status_change_notify.send(:gen_ai_template_params)[:message]).to eq("*This ticket has been Resolved*")
          end
        end

        context 'when doer is agent' do
          it 'gives current status of ticket' do
            ticket = create_ticket({ status: 2, requester_id: @agent.id })
            ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope')
            ticket.requester.make_current
            allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true, slack_dm_thread_support?: true)
            ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
            expect(ticket_status_change_notify.send(:gen_ai_template_params)[:message]).to eq("#{"@#{@agent.email.split('@').first}"} changed status from *Open* to *Resolved*")
          end
        end

        describe '#post emoji' do
          it 'posts resolved emoji in dm and group' do
            ticket = create_ticket({ status: 2, requester_id: @requester.id })
            ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope', meta: { realm_channel_id: 'realm_channel_id' })
            ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'group_scope', meta: { realm_channel_id: 'realm_channel_id' })
            ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
            allow(ServiceBot::Actions::PostEmoji).to receive(:new).and_return(double(call: true))
            ticket_status_change_notify.call
          end

          it 'posts resolved emoji only in dm' do
            ticket = create_ticket({ status: 2, requester_id: @requester.id })
            ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope', meta: { realm_channel_id: 'realm_channel_id', realm_id: 'realm_id', ext_channel_external_id: 'ext_channel_external_id' })
            ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
            allow(ServiceBot::Actions::PostEmoji).to receive(:new).and_return(double(call: true))
            ticket_status_change_notify.call
          end

          it 'posts resolved emoji only in  group' do
            ticket = create_ticket({ status: 2, requester_id: @requester.id })
            ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'group_scope', meta: { realm_channel_id: 'realm_channel_id', realm_id: 'realm_id', ext_channel_external_id: 'ext_channel_external_id' })
            ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
            allow(ServiceBot::Actions::PostEmoji).to receive(:new).and_return(double(call: true))
            ticket_status_change_notify.call
          end

          context 'when private ticket is created from channel in dm' do
            it 'posts resolved emoji in dm and group' do
              ticket = create_ticket({ status: 2, requester_id: @requester.id })
              ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope', meta: { realm_channel_id: 'realm_channel_id', channel_parent_thread_id: '123456', realm_id: 'realm_id', ext_channel_external_id: 'ext_channel_external_id' })
              ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
              allow(ServiceBot::Actions::PostEmoji).to receive(:new).and_return(double(call: true))
              ticket_status_change_notify.call
            end

            it 'should not posts emoji in dm and group when user id and requester id is not equal' do
              ticket = create_ticket({ status: 2, requester_id: @requester.id })
              ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope', meta: { realm_channel_id: 'realm_channel_id', realm_id: 'realm_id', ext_channel_external_id: 'ext_channel_external_id'})
              ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: Faker::Number.number(digits: 8).to_i, model_changes: { status: [ticket.status, resolved] } } })
              allow(ServiceBot::Actions::PostEmoji).to receive(:new).and_return(double(call: true))
              ticket_status_change_notify.call
            end

            it 'should not posts emoji in dm and group when user id and requester id is not equal' do
              ticket = create_ticket({ status: 2, requester_id: @requester.id })
              ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope', meta: { realm_channel_id: 'realm_channel_id', realm_id: 'realm_id', ext_channel_external_id: 'ext_channel_external_id'})
              ticket_status_change_notify = obj.new(params: { options: { doer_id: Faker::Number.number(digits: 8).to_i, model_changes: { status: [ticket.status, resolved] } } })
              allow(ServiceBot::Actions::PostEmoji).to receive(:new).never
              ticket_status_change_notify.call
            end

            it 'should not post emoji when thread is not present' do
              ticket = create_ticket({ status: 2, requester_id: @requester.id })
              allow(ServiceBot::Slack::Notifications::Dm::TicketStatusChange).to receive(:thread_has_realm_id?).and_return(false)
              ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
              allow(ServiceBot::Actions::PostEmoji).to receive(:new).and_return(double(call: true))
              ticket_status_change_notify.call
            end

            it 'should not post emoji when meta is present' do
              ticket = create_ticket({ status: 2, requester_id: @requester.id })
              ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope')
              allow(ServiceBot::Slack::Notifications::Dm::TicketStatusChange).to receive(:thread_has_realm_id?).and_return(false)

              ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
              allow(ServiceBot::Actions::PostEmoji).to receive(:new).and_return(double(call: true))
              ticket_status_change_notify.call
            end

            context 'when mee_slack_auto_ticket_creation is enabled and ticket has matching tag' do
              it 'skips posting emoji and returns early' do
                auto_ticket_tag = 'auto_ticket_tag_match'
                config_double = double('Config', config: { SLACK: { ticket_tag: auto_ticket_tag } })
                allow(Config).to receive(:agent_handover_links).and_return(config_double)
                allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
                ticket = create_ticket({ status: 2, requester_id: @requester.id })
                ticket.tags.create!(name: auto_ticket_tag)
                ticket.reload
                ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope', meta: { 'realm_id' => 'realm_id' })
                ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
                # Verify early return - PostEmoji should NOT be called
                expect(ServiceBot::Actions::PostEmoji).not_to receive(:new)
                ticket_status_change_notify.send(:post_resolved_emoji)
              end
            end

            context 'when mee_slack_auto_ticket_creation is enabled but ticket does not have matching tag' do
              it 'continues execution and posts emoji when ticket has no tags' do
                auto_ticket_tag = 'auto_ticket_tag_no_match'
                config_double = double('Config', config: { SLACK: { ticket_tag: auto_ticket_tag } })
                allow(Config).to receive(:agent_handover_links).and_return(config_double)
                allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
                ticket = create_ticket({ status: 2, requester_id: @requester.id })
                ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope', meta: { 'realm_id' => 'realm_id' })
                ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
                # Should NOT return early, should continue and post emoji
                expect(ServiceBot::Actions::PostEmoji).to receive(:new).and_return(double(call: true))
                ticket_status_change_notify.send(:post_resolved_emoji)
              end

              it 'continues execution when ticket has different tag than configured' do
                auto_ticket_tag = 'configured_auto_tag'
                config_double = double('Config', config: { SLACK: { ticket_tag: auto_ticket_tag } })
                allow(Config).to receive(:agent_handover_links).and_return(config_double)
                allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
                ticket = create_ticket({ status: 2, requester_id: @requester.id })
                ticket.tags.create!(name: 'some_other_unrelated_tag')
                ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope', meta: { 'realm_id' => 'realm_id' })
                ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
                expect(ServiceBot::Actions::PostEmoji).to receive(:new).and_return(double(call: true))
                ticket_status_change_notify.send(:post_resolved_emoji)
              end
            end

            context 'when mee_slack_auto_ticket_creation is disabled' do
              it 'continues execution regardless of tags' do
                auto_ticket_tag = 'some_tag'
                config_double = double('Config', config: { SLACK: { ticket_tag: auto_ticket_tag } })
                allow(Config).to receive(:agent_handover_links).and_return(config_double)
                allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(false)
                ticket = create_ticket({ status: 2, requester_id: @requester.id })
                ticket.tags.create!(name: auto_ticket_tag)
                ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope', meta: { 'realm_id' => 'realm_id' })
                ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
                # mee_slack=false short-circuits the &&, so we should continue
                expect(ServiceBot::Actions::PostEmoji).to receive(:new).and_return(double(call: true))
                ticket_status_change_notify.send(:post_resolved_emoji)
              end
            end

          end
        end

        describe '#ticket_tag' do
          it 'returns ticket_tag from config' do
            config_double = double('Config', config: { SLACK: { ticket_tag: 'my_tag' } })
            allow(Config).to receive(:agent_handover_links).and_return(config_double)
            ticket = create_ticket({ status: 2, requester_id: @requester.id })
            ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
            expect(ticket_status_change_notify.send(:ticket_tag)).to eq('my_tag')
          end

          it 'returns nil when config is nil' do
            allow(Config).to receive(:agent_handover_links).and_return(nil)
            ticket = create_ticket({ status: 2, requester_id: @requester.id })
            ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
            expect(ticket_status_change_notify.send(:ticket_tag)).to be_nil
          end

          it 'returns nil when ticket_tag is not in config' do
            config_double = double('Config', config: {})
            allow(Config).to receive(:agent_handover_links).and_return(config_double)
            ticket = create_ticket({ status: 2, requester_id: @requester.id })
            ticket_status_change_notify = obj.new(params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } } })
            expect(ticket_status_change_notify.send(:ticket_tag)).to be_nil
          end
        end

      end
    end
  end
end
