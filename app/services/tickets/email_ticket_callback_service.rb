# frozen_string_literal: true

module Tickets
  class EmailTicketCallbackService < ApplicationService
    include ParserUtil

    attr_reader :ticket, :context

    EMAIL_TICKET_KBASE_URL = 'https://support.freshservice.com/en/support/solutions/articles/50000011520-email-collaboration'.freeze

    def initialize(ticket, context)
      @ticket = ticket
      @context = context
    end

    def call
      case context
      when :create
        add_note_for_emails_in_same_workspace
      when :update
        handle_movement_for_email_ticket
        add_ticket_note_on_restore
      end
    end

    private

    # Handles actions required when a ticket's workspace is changed, such as updating Redis and adding informational notes to related tickets in the same workspace.
    # This is triggered after a ticket update if the workspace_id has changed and the ticket is an email ticket.
    def handle_movement_for_email_ticket
      return unless ticket.saved_change_to_workspace_id?

      tickets_hash = email_thread_ticket_mapping
      return if tickets_hash.blank?
      old_workspace_id, new_workspace_id = ticket.saved_change_to_workspace_id
      valid_tickets, all_ticket_ids = tickets_in_ws(tickets_hash, new_workspace_id)
      update_redis_for_ticket_movement(tickets_hash, old_workspace_id, new_workspace_id, all_ticket_ids)
      return if valid_tickets.length <= 1 # No other tickets in the workspace, no action needed

      add_notes_for_tickets_in_same_workspace(valid_tickets)
    end

    # Handles actions required when a deleted ticket is restored, such as adding an informational note about related tickets in the same workspace.
    # This is triggered after a ticket update if the deleted field has changed and the ticket is an email ticket.
    def add_ticket_note_on_restore
      return unless ticket_restored?

      tickets_hash = email_thread_ticket_mapping
      return if tickets_hash.blank?

      valid_tickets, _ = tickets_in_ws(tickets_hash, ticket.workspace_id)
      return if valid_tickets.length <= 1

      add_notes_for_tickets_in_same_workspace(valid_tickets)
    end

    def ticket_restored?
      (ticket.saved_change_to_deleted? && !ticket.deleted) || (ticket.saved_change_to_spam? && !ticket.spam)
    end

    # Adds a note for tickets created when the "to" section has multiple email configs from the same workspace.
    # This is triggered after a ticket is created and is an email ticket.
    def add_note_for_emails_in_same_workspace
      return unless WorkspaceStrategies::Helpers::EmailTicket.fetch(:can_add_multi_email_within_ws_note?)
      all_emails = extract_emails(collect_all_emails)
      return if all_emails.size <= 1

      ticket_email_configs = fetch_ticket_email_configs(all_emails)
      return if ticket_email_configs.size <= 1

      email_config_map = build_email_config_map(all_emails, ticket_email_configs)
      enqueue_note_worker([ticket.id], note_content_for_multiple_emails_within_same_ws(email_config_map))
    end

    def fetch_ticket_email_configs(all_emails)
      Account.current.email_configs.includes(:group)
        .where(
          '(to_email IN (:emails) OR reply_email IN (:emails)) AND workspace_id = :ws_id',
          emails: all_emails,
          ws_id: ticket.workspace_id
        )
    end

    def build_email_config_map(all_emails, ticket_email_configs)
      all_emails.each_with_object({}) do |email, map|
        config = ticket_email_configs.find { |ec| compare_emails(ec.to_email, email) || compare_emails(ec.reply_email, email) }
        map[email] = config if config
      end
    end

    def collect_all_emails
      Array(ticket.to_emails) + Array(ticket.cc_email.dig(:tkt_cc)) + Array(ticket.cc_email.dig(:tkt_bcc))
    end

    def enqueue_note_worker(ticket_ids, html_content)
      SidekiqWorker.enqueue(
        Ticket::AddPrivateNoteWorker,
        {
          ticket_ids: ticket_ids,
          note: html_content,
          user_id: Account.current.system_user_from_cache.id
        }
      )
    end

    def note_content_for_multiple_emails_within_same_ws(email_config_map)
      language = Account.current.system_user_from_cache.language
      bullet_list = email_config_map.map do |email, config|
        if config.group.present?
          I18n.t('helpdesk.tickets.note.agent_grp_mapped_address', address: email, group_name: config.group.name, locale: language)
        else
          I18n.t('helpdesk.tickets.note.no_agent_grp_mapped_address', address: email, locale: language)
        end
      end.join(' ')

      I18n.t('helpdesk.tickets.note.creation_notice_html', ws: ticket.workspace.name, bullet_list: bullet_list, assigned_address: assigned_address(ticket), locale: language)
    end

    def assigned_address(ticket)
      email_config = ticket.email_config
      email_config.custom_mailbox.present? ? email_config.reply_email : ticket.to_email
    end

    def email_thread_ticket_mapping
      tickets_hash = WorkspaceStrategies::Helpers::EmailTicket.fetch(
        :get_ticket_details_from_redis,
        account: Account.current,
        message_id: parent_email_message_id
      )
      return if tickets_hash.nil? || tickets_hash.key?('default') # skip processing for existing email threads(started before flag enablement)

      tickets_hash
    end

    def parent_email_message_id
      ticket.header_info[:message_ids].to_a.first
    end

    def tickets_in_ws(tickets_hash, workspace_id)
      ticket_ids = (tickets_hash.fetch(workspace_id.to_s, '').split(':').first || '').split(',')
      ticket_ids << ticket.display_id.to_s unless ticket_ids.include?(ticket.display_id.to_s)
      valid_tickets = Account.current.tickets.visible.where(display_id: ticket_ids, workspace_id: ticket.workspace_id)
      [valid_tickets, ticket_ids]
    end

    def add_notes_for_tickets_in_same_workspace(tickets)
      # Build ticket URLs
      language = Account.current.system_user_from_cache.language
      ticket_urls = tickets.map do |tkt|
        I18n.t('helpdesk.tickets.note.ticket_url_html', host: tkt.portal.host, id: tkt.display_id, human_display_id: tkt.human_display_id, locale: language)
      end.join(', ')

      return if ticket_urls.blank?

      html_content = I18n.t('helpdesk.tickets.note.note_on_move', ws: ticket.workspace.name, tickets: ticket_urls, kbase_url: EMAIL_TICKET_KBASE_URL, locale: language)
      enqueue_note_worker(tickets.map(&:id), html_content)
    end

    def update_redis_for_ticket_movement(tickets_hash, old_workspace_id, new_workspace_id, ticket_ids)
      latest_msg_id = tickets_hash.fetch(old_workspace_id.to_s, '').split(':').last
      Ticket::EmailTicketHelper.set_ticket_hash_with_message_id(ticket.account, parent_email_message_id, ticket_ids, latest_msg_id: latest_msg_id, workspace_id: new_workspace_id, acc_level_thread: false)
    end
  end
end
