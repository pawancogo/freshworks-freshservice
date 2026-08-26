# frozen_string_literal: true

module Helpdesk::ConversationsUtility
  def conversations_before(scoper:, offset: 0, limit: 20, associations: [])
    limit = 20 if limit.to_i > 20
    scoper.includes(associations).newest_first
                                 .offset(offset)
                                 .limit(limit.to_i)
                                 .reverse
  end

  def load_conversations(note_params)
    scoper = note_params[:scoper]
    limit = (note_params[:limit]&.to_i > 20) ? 20 : note_params[:limit]
    offset = note_params[:offset] || 0
    order_clause = note_params[:order_clause]
    scoper.includes(note_params[:associations]).offset(offset).limit(limit).order(order_clause)
  end
end
