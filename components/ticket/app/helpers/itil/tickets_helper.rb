module Itil::TicketsHelper
  include Itil::ItilHelperMethods
  include Redis::OthersRedis
  include Itil::ApprovalHelperMethods

  def fetch_child_tickets_from_redis(parent_ticket)
  	get_others_redis_hash((Itil::RedisKeys::REQUEST_ITEM_SUMMARY % {:account_id => parent_ticket.account_id, :ticket_id => parent_ticket.id}))
  end
end
