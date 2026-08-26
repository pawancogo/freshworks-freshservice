require_relative '../../spec_helper'

module Ticket
  RSpec.describe TicketStatusesController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    before { setup }
    it("index") do
      status_ids = Helpdesk::TicketStatus.status_objects_from_cache(Account.current).each_with_object({}) do |status, status_ids|
        status_ids[status.status_id.to_s] = status.name
      end
      get(:index, controller_params)
      assert_response(200)
      expect(status_ids).to(eq(JSON.parse(response.body)))
    end
  end
end
