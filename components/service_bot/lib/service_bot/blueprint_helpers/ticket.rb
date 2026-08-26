# frozen_string_literal: true

module ServiceBot::BlueprintHelpers::Ticket

  def get_status(options, position)
    is_agent = options[:notify_to].agent?
    ch_status_name(options[:model_changes][:status].try(position), is_agent)
  end

  def ch_status_name(status_id, is_agent)
    status = ch_status_list.find { |i| i[:status_id] == status_id }
    is_agent ? status[:name] : status[:customer_display_name]
  rescue
    I18n.t('none')
  end

  def notification_status(ticket, notify_to)
    notify_to.agent? ? ticket.status_hash : ticket.requester_status_hash
  end

  def ch_status_list
    Helpdesk::TicketStatus.statuses_list(Account.current)
  end
end
