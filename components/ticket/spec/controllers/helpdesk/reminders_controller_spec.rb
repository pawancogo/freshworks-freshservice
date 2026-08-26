require_relative '../../spec_helper'

RSpec.describe Helpdesk::RemindersController do
  include TicketHelper
  include GroupHelper
  include Redis::TicketsRedis
  include Redis::RedisKeys

  setup :activate_authlogic

  before do
    @account.reload
    @test_ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "Reminders"}))
    @group = @account.groups.first
    log_in(@agent)
  end

end
