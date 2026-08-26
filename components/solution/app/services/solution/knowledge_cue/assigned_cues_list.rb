# frozen_string_literal: true
class Solution::KnowledgeCue::AssignedCuesList
  attr_accessor :assigned_cues_list, :options, :accessible_items
  include Solution::KnowledgeCue::ItemHelper

  def initialize(ml_response, options = {})
    @assigned_cues_list = set_cues_list(ml_response[:cue_snapshots]).group_by(&:ticket_id)
    @ticket_ids = @assigned_cues_list.keys
    @options = options
  end

  def cues_list_details
    load_cue_tickets.each_with_object([]) do |cue_ticket, cue_details_arr|
      ticket_res = ::Ticket::TicketBlueprint.render_as_hash(cue_ticket, blueprint_options)
      assigned_cue = assigned_cues_list[cue_ticket_id(cue_ticket)].first
      cue_details_arr << { id: assigned_cue.id, summary_text: assigned_cue.summary_text, is_assigned: true }.merge!(ticket_res)
    end
  end

  private

  def set_cues_list(cue_snapshots)
    cue_snapshots.map do |cue_snapshots|
      Solution::KnowledgeCue::AssignedCue.new(cue_snapshots)
    end
  end

  def load_cue_tickets
    @accessible_items = Account.current.tickets.visible.includes([:ticket_status, :responder_fetch_selected_only]).where(filter_condition).where.not(status: ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES).order(created_at: :desc, "#{ticket_order_by}": :desc)
    paginate_items(@accessible_items)
  end

  def blueprint_options
    { view: :knowledge_cue_ticket, associations: [:ticket_status, :responder] }
  end

  def filter_condition
    Account.current.kbase_insights_v2? ? { display_id: @ticket_ids} : { id: @ticket_ids }
  end

  def cue_ticket_id(cue_ticket)
    Account.current.kbase_insights_v2? ? cue_ticket.display_id.to_s : cue_ticket.id
  end

  def ticket_order_by
    Account.current.kbase_insights_v2? ? :display_id : :id
  end
end
