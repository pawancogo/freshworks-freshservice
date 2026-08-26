# frozen_string_literal: true

module Ocs
  module ChannelHelper
    def oncall_ticket
      create_ticket({ status: 2, subject: 'ocs ticket' })
    end

    def notify_to
      2.times { add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id}) }
      @account.agents.select('user_id').limit(3).map do |agent|
        { user_id: agent.user_id, notification_log_id: SecureRandom.hex, type: :agent}
      end
    end

    def service_bot_stub
      [
        Integrations::InstalledApplication.new(
          {
            application: Integrations::Application.new({ id: 3 }),
            configs:
              {
                inputs:
                  {
                    channel_id: Faker::Number.number(digits: 8),
                    notifications: { ticket_status_change: true, ticket_reply: true, sr_approval: true, change_approval: true },
                    virtual_agent: true
                  }
              }
          }
        ),
        Integrations::InstalledApplication.new(
          {
            application: Integrations::Application.new({ id: 4 }),
            configs:
              {
                inputs:
                  {
                    channel_id: Faker::Number.number(digits: 8),
                    notifications: { ticket_status_change: true, ticket_reply: true, sr_approval: true, change_approval: true },
                    virtual_agent: true,
                    app_name: 'msteams'
                  }
              }
          }
        )
      ]
    end

    def ticket_created_params
      {
        ticket_display_id: oncall_ticket.display_id,
        notify_to: notify_to
      }
    end

    def ticket_updated_params(action_id: :acknowledge, oncall_ticket:)
      {
        ticket_display_id: oncall_ticket.display_id,
        notify_to: notify_to,
        action_id: action_id,
        performer_id: @agent.id
      }
    end

    def ticket_params_invalid_channel_and_template
      ticket_created_params.merge({
        channel_type: 'hangout',
        template: 'ticket_deleted_notification_hangout'
      })
    end

    def ticket_created_keys
      [:acknowledged_by, :callback_meta, :can_reply, :description, :display_id, :due_by, :group, :human_display_id, :icon_url, :ocs_agent_actions, :priority, :status, :subject, :ticket_link, :ticket_type, :private_note_privilege, :requester_name, :notification_type]
    end

    def ticket_updated_keys
      [:acknowledged_by, :action_id, :can_reply, :description, :display_id, :due_by, :group, :human_display_id, :icon_url, :performer_name, :priority, :status, :subject, :ticket_link, :ticket_type, :private_note_privilege, :requester_name, :notification_type]
    end

    def ticket_updated_keys_notify_params
      ticket_updated_keys.concat([:callback_meta])
    end

    def message_payload_factory_keys
      [:is_markdown, :body, :realm, :realm_thread_id, :realm_workspace_id, :reference_id, :user_email]
    end

    def ocs_action_on_non_ocs_ticket(params)
      obj = described_class.new(params)
      ocs_ticket.update(group_id: nil)
      expect(obj.call).to be_nil
      expect(obj.send(:ticket_update_error).values.first).to eq([ I18n.t('ticket.oncall.invalid_ticket') ])
    end

    def ocs_action_on_resolved_closed_ticket(params, action)
      obj = described_class.new(params)
      ocs_ticket.skip_closure_rules = true
      ocs_ticket.update(status: ::Ticket::ApiTicketConstants::RESOLVED)
      expect(obj.call).to be_nil
      expect(obj.send(:ticket_update_error).values.first).to eq([ I18n.t('ticket.oncall.resolved_ticket', status_name: ocs_ticket.reload.status_name.downcase, action: action) ])
    end

    def ocs_action_on_deleted_ticket(params, action)
      obj = described_class.new(params)
      ocs_ticket.update(deleted: true)
      expect(obj.call).to be_nil
      expect(obj.send(:ticket_update_error).values.first).to eq([ I18n.t('ticket.oncall.deleted_ticket', action: action) ])
    end

    def ocs_action_on_spam_ticket(action, params)
      obj = described_class.new(params)
      ocs_ticket.update(spam: true)
      if action.eql?('acknowledge')
        expect(obj.call).to be_nil
      else
        expect(obj.call).to be_truthy
      end
      expect(obj.send(:update_channel_hook_and_send_notification)).to be_truthy
    end
  end
end
