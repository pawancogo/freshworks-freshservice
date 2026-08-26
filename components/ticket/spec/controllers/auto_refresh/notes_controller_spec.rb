require_relative '../../spec_helper'

describe Helpdesk::NotesController do
  include TicketHelper

  setup :activate_authlogic

  before do
    @account.reload
    log_in(@agent)
  end

  it "should create a note and add to auto_refresh queue" do
    existing_note_subscribers = RabbitMq::Keys::NOTE_SUBSCRIBERS
    existing_ticket_subscribers = RabbitMq::Keys::TICKET_SUBSCRIBERS
    RabbitMq::Keys::NOTE_SUBSCRIBERS = ["auto_refresh"]
    RabbitMq::Keys::TICKET_SUBSCRIBERS = ["auto_refresh"]
    RABBIT_MQ_ENABLED = true
    prev_job_count = Sidekiq::Queue.new("realtime_high").size

    Sidekiq::Testing.disable! do
      test_ticket = create_ticket({:status => 2 })
      now = (Time.now.to_f*1000).to_i
      post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>#{now}</p>"} },
                    :ticket_id => test_ticket.display_id, :showing => "activities", :since_id => "-1" }
      Sidekiq::Queue.new("realtime_high").size.should >= prev_job_count + 2
    end

    # Reset the mode
    RABBIT_MQ_ENABLED = false
    RabbitMq::Keys::NOTE_SUBSCRIBERS = existing_note_subscribers
    RabbitMq::Keys::TICKET_SUBSCRIBERS = existing_ticket_subscribers
  end

end