# frozen_string_literal: true
class Solution::KnowledgeCue::CueDetails
  CUE_ATTRIBUTES = %i(id summary_text summary keywords mentions_count tickets_count mentions_over_days
                     trending_over_days trending_perc trending_percentage feedback_data)
  attr_accessor(*CUE_ATTRIBUTES)
  attr_accessor :ml_tickets, :trending, :options

  include Solution::KnowledgeCue::ItemHelper

  def initialize(ml_response, options = {})
    set_instance_vars(ml_response)
    @ml_tickets = ticket_ids(ml_response)
    set_trending_key(ml_response)
    @options = options
  end

  def association_details
    permissible_tickets_hash = ::Ticket::TicketBlueprint.render_as_hash(load_cue_tickets, blueprint_options)
    permissible_tickets_hash.merge(meta: meta_information(@accessible_items))
  end

  def feedback
    feedback_info = feedback_data || {}
    feedback_info.slice!(*Solution::KnowledgeCue::Constants::CUE_FEEDBACK_DETAILS)
    feedback_info
  end

  def assigned?
    options[:assigned].eql?('true')
  end

  def keywords_info
    Account.current.kbase_insights_v2? ? keywords : keywords.to_s.scan(/(?:\w+\s*)*/).reject(&:blank?)
  end

  private

  def set_instance_vars(ml_response)
    CUE_ATTRIBUTES.each do |var|
      instance_variable_set("@#{var}", (ml_response.dig(var) || ml_response.dig(:metrics, var)))
    end
  end

  def set_trending_key(ml_response)
    @trending = ml_response.key?(:is_trending) ? ml_response.slice(:is_trending) : ml_response.slice(:was_trending)
  end

  def load_cue_tickets
    @accessible_items = Account.current.tickets.visible.includes([:group, :responder_fetch_selected_only]).where(filter_condition).permissible(User.current)
    cue_tickets = paginate_items(@accessible_items).group_by(&paginate_group_by)
    ordered_cue_ticket_ids = ml_tickets & cue_tickets.keys
    maintain_sort_order(ordered_cue_ticket_ids, cue_tickets)
  end

  def maintain_sort_order(ordered_cue_ticket_ids, cue_tickets)
    ordered_cue_ticket_ids.each_with_object([]) do |tkt_id, arr|
      cue_ticket = cue_tickets[tkt_id]&.first
      arr << cue_ticket if cue_ticket.present?
    end
  end

  def blueprint_options
    { view: :knowledge_cue_ticket, root: :details, associations: [:group, :responder] }
  end

  def ticket_ids(ml_response)
    Account.current.kbase_insights_v2? ? ml_response.dig(:tickets).map { |item| item[:id] } : Array(ml_response.dig(:metrics, :ticket_ids)).map(&:to_i)
  end

  def filter_condition
    Account.current.kbase_insights_v2? ? { display_id: ml_tickets} : { id: ml_tickets }
  end

  def paginate_group_by
    Account.current.kbase_insights_v2? ? :display_id : :id
  end
end
