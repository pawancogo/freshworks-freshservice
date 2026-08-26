require_relative '../../spec_helper'

describe Helpdesk::SubscriptionsController do
  include TicketHelper
  include MobileHelper
  include GroupHelper

  before do
    @group = @account.groups.first
    @account.reload
    api_login
  end

end