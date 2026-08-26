# frozen_string_literal: true
module Ticket::TicketField::TicketSource

  def update_ticket_source(src_choices) 
    return if src_choices.empty?
    source_list = account.ticket_sources.index_by(&:choice_id) #Fetch entries from db
    src_choices.each.with_index(1) do |src,position|
      next if src['deleted']
      src.symbolize_keys!
      is_custom = TicketConstants::SOURCE_NAMES_BY_KEY[src[:choice_id]].blank?
      source = source_list[src[:choice_id]]
      source = account.ticket_sources.build if !source && (is_custom || src[:can_build])
      source[:value] = (is_custom || (Account.current.ticket_field_custom_label? && src[:name] != src[:default_name])) ? src[:name] :
                        TicketConstants::SOURCE_NAMES_BY_KEY[src[:choice_id]]
      source[:position] = src[:position] || position
      source[:visible] = src[:visible]
      source[:default] = src[:default] if src[:default]
      source[:choice_id] = src[:choice_id] if src[:default].present? && src[:choice_id]
      source[:api_name] = src[:api_name] if src[:api_name]
      source.save
    end
  end
  
end