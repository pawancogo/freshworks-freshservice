# frozen_string_literal: true
module Ticket
  class ResolvedSimilarTicketsService
    include PaginationCommonMethods

    def initialize(ticket:)
      @ticket = ticket
    end

    def cache_resolved_ticket_ids(resolved_ticket_ids)
      return if resolved_ticket_ids.blank?
      BaseRedis.set_key_and_expiry(resolved_similar_ticket_ids_redis_key, resolved_ticket_ids.to_json, Ticket::FreddyTicketConstants::METADATA_CACHE_EXPIRY)
    end

    def similar_ticket_meta
      {
        similar_tickets: previous_and_next(cached_ids, @ticket.display_id)
      }
    end

    private

    def cached_ids
      cached_value = BaseRedis.get_key(resolved_similar_ticket_ids_redis_key)
      cached_value.present? ? JSON.parse(cached_value) : []
    end

    def resolved_similar_ticket_ids_redis_key
      @resolved_similar_ticket_ids_redis_key ||= Ticket::FreddyTicketConstants::REDIS_KEYS[:resolved_similar_ticket_ids] % {
        account_id: Account.current.id,
        user_id: User.current.id
      }
    end
  end
end
