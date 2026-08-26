# frozen_string_literal: true
module Ticket
  class SuggestInitiatingClosedChange
    include PaginationCommonMethods

    def initialize(ticket: nil)
      @ticket = ticket
    end

    def cache_initiating_change_suggestions(closed_change_ids)
      return if closed_change_ids.blank? || @ticket.blank?
      cache_data = {
        ticket_id: @ticket.id,
        change_ids: closed_change_ids
      }
      BaseRedis.set_key_and_expiry(closed_initiating_change_ids_redis_key, cache_data.to_json, Ticket::FreddyTicketConstants::METADATA_CACHE_EXPIRY)
    end

    def cached_data
      @cached_data ||= begin
        cached_value = BaseRedis.get_key(closed_initiating_change_ids_redis_key)
        cached_value ? JSON.parse(cached_value).with_indifferent_access : {}
      end
    end

    def cached_closed_change_ids
      cached_data[:change_ids] || []
    end

    def cached_ticket_id
      cached_data[:ticket_id]
    end

    def initiating_change_meta(change_display_id: nil)
      {
        initiating_changes: previous_and_next(unassociated_closed_change_ids, change_display_id)
      }
    end

    private

    def unassociated_closed_change_ids
      cached_closed_change_ids - (ticket&.assoc_change_causes_ids || [])
    end

    def ticket
      @ticket ||= Account.current.tickets.find_by(id: cached_ticket_id)
    end

    def closed_initiating_change_ids_redis_key
      @closed_initiating_change_ids_redis_key ||= Ticket::FreddyTicketConstants::REDIS_KEYS[:closed_initiating_change_ids] % { account_id: Account.current.id, user_id: User.current.id }
    end
  end
end
