require_relative '../../spec_helper'

describe Helpdesk::TicketsController do
  include TicketHelper
  include GroupHelper
  include Redis::OthersRedis

  setup :activate_authlogic

  before do
    @account.reload
    log_in(@agent)
  end

  # Ticket Autorefresh - Sidekiq disable mode on - since sidekiq/testing is included in spec_helper
  describe "Ticket Autorefresh" do

    before_all do
      @existing_ticket_subscribers = RabbitMq::Keys::TICKET_SUBSCRIBERS
      @account.features.auto_refresh.create
      RabbitMq::Keys::TICKET_SUBSCRIBERS = ["auto_refresh"]
      RABBIT_MQ_ENABLED = true
      @ar_queue = Sidekiq::Queue.new('realtime_high')
    end

    it 'should not send the subscriber properties in ticket payload for index page', :sidekiq_testing_disable do
      expect($sqs_autorefresh).not_to receive(:send_message)
      Sidekiq::Testing.inline! do
        create_ticket({:status => 2, :source => 2, :requester_id => @agent.id }) #requester_id set to current_user to avoid meta note creation
      end
    end

  end  # Ticket Autorefresh ends here

end
