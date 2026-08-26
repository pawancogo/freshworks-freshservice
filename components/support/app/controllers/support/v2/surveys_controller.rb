# frozen_string_literal: true

class Support::V2::SurveysController < Support::V2::BaseController
  include ::Bot::SurveyMethods

  # PUT : Ticket Customer Satisfaction
  def rating
    return record_not_found if ticket.nil?
    return forbidden unless can_give_survey?
    add_survey_feedback
    render_response
  end

  private

  def can_give_survey?
    (ticket.requester_id == current_user.id) and
    current_user.has_customer_ticket_permission?(ticket)
  end

  def ticket
    @ticket ||= scoper.find_by(display_id: params[:id])
  end

  def scoper
    current_account.tickets.visible
  end
end
