# frozen_string_literal: true
class Solution::KnowledgeCue::AssignedCue
  attr_accessor :id, :ticket_id, :summary_text

  def initialize(ml_response)
    @ml_response = ml_response
    @ticket_id = assigned_cue_ticket_id
    @summary_text = @ml_response[:summary_text]
    @id = @ml_response[:id]
  end

  private

  def get_ticket_id
    source_reference.split(Solution::KnowledgeCue::Constants::FREDDY_TICKET_IDENTIFIER).last.to_i if source_reference.present?
  end

  def assigned_cue_ticket_id
    @ml_response[:ticket_id] || get_ticket_id
  end

  def source_reference
    @ml_response[:source_reference]
  end
end
