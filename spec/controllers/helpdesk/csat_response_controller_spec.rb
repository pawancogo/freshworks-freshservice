# frozen_string_literal: true
require 'spec_helper'

describe Helpdesk::CsatResponseController do
  include TicketHelper

  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
    @test_ticket = create_ticket({ status:2 })
  end

  it 'should show the CSAT response' do
    get :show, params: { id: @test_ticket.display_id }
  end
end
