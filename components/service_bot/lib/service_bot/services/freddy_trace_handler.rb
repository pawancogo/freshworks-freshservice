# frozen_string_literal: true

class ServiceBot::Services::FreddyTraceHandler
  HANDLERS = {
    construct_sr_info: ServiceBot::Services::FreddyTrace::ClickPlaceRequest,
    open_ticket_form: ServiceBot::Services::FreddyTrace::ClickRaiseTicket
  }.with_indifferent_access

  HANDLERS.default = ServiceBot::Services::FreddyTrace::DoNothing
  def initialize(params:)
    @params = params
  end

  def call
    HANDLERS[@params['task_action']].new(params: @params).call
  end
end
