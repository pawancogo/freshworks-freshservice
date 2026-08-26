require_relative '../../spec_helper'

describe Helpdesk::SubscriptionsController do
  include TicketHelper
  include GroupHelper

  setup :activate_authlogic

  before do
    @account.reload
    @test_ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "subscription"}))
    @group = @account.groups.first
    login_admin
  end

end
