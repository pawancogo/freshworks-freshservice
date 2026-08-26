# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::Msteams::Notifications::GroupHandler
  NOTIFICATION_HANDLERS = {
    ticket_reply: ServiceBot::Msteams::Notifications::Group::TicketReply,
    ticket_note: ServiceBot::Msteams::Notifications::Group::TicketReply,
    ticket_status_or_priority_changed: ServiceBot::Msteams::Notifications::Group::TicketPropertyUpdate,
    group_updated: ServiceBot::Msteams::Notifications::Group::TicketAssign
  }.with_indifferent_access

  def initialize(channel: :msteams, config_name:, object_id: nil, options: {})
    @channel = channel
    @config_name = config_name.to_sym
    @obj_id = object_id
    @options = options.deep_symbolize_keys!
  end

  def call
    return unless send_group_notification?
    NOTIFICATION_HANDLERS[@config_name].new(params: { object_id: @obj_id, options: @options }).call
  end

  private

  def ticket
    @ticket ||= begin
               case @config_name
               when :group_updated, :ticket_status_or_priority_changed
                 ticket_obj
               when :ticket_reply, :ticket_note
                 note.notable
               end
             end
  end

  def send_group_notification?
    ticket.present? && ticket.group.present? && service_bot_mapping.present?
  end

  def service_bot_mapping
    @_service_bot_mapping ||= Account.current.servicebot_mappings.msteams.find_by(mappable_id: ticket.group.id)
  end

  def note
    Account.current.notes.visible.find_by(id: @obj_id)
  end

  def ticket_obj
    Account.current.tickets.find_by(id: @obj_id)
  end
end
