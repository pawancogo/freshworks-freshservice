require_relative '../../../spec_helper'

describe Helpdesk::ConversationsController do
  include TicketHelper

  setup :activate_authlogic

  before do
    @account.reload
    log_in(@agent)
    @test_ticket = create_ticket({ status: 2 })
    @test_ticket.notes.destroy_all
  end
  
  it "should not add a private note to a ticket when the source does not include in the list" do
    post :note, format: 'js', params: {
                   :helpdesk_note => { :note_body_attributes =>{ :body => Faker::Lorem.sentence(word_count: 3)},
                                        :private => "true",
                                        :source => "19"
                                      },
                   :ticket_status => "",
                   :showing => "notes",
                   :ticket_id => @test_ticket.display_id
                  }
    expect(response.media_type).to be_eql(Mime[:js].to_s)
    private_note = @account.tickets.find(@test_ticket.id).notes.last
    private_note.should be_nil
  end
  
  it "should not add the reply to a ticket when source has a non numerical value" do
    note_body = Faker::Lorem.sentence(word_count: 3)
    cc_email = Faker::Internet.email
    bcc_email = Faker::Internet.email
    Resque.inline = true
    source_text = Faker::Lorem.words(number: 2).join(" ")
    post :reply, format: 'js', params: { :reply_email => { :id => "support@#{@account.full_domain}" },
                   :helpdesk_note => { :note_body_attributes =>{ :body_html => "<div>#{note_body}</div>",
                                                              :full_text_html =>"<div>#{note_body}</div>"},
                                        :cc_emails => cc_email,
                                        :bcc_emails => bcc_email,
                                        :private => "false",
                                        :source => source_text,
                                        :to_emails => Faker::Internet.email,
                                        :from_email => "support@#{@account.full_domain}"
                                      },
                   :ticket_status => "",
                   :showing => "notes",
                   :ticket_id => @test_ticket.display_id
                  }
    Resque.inline = false
    expect(response.media_type).to be_eql(Mime[:js].to_s)
    reply_note = @account.tickets.find(@test_ticket.id).notes.last
    reply_note.should be_nil
  end
  
  it "should forward a ticket that has invalid source, setting the source as forward email" do
    fwd_body = Faker::Lorem.sentence(word_count: 3)
    post :forward, format: 'js', params: { :reply_email => { :id => "support@#{@account.full_domain}" },
                   :helpdesk_note => { :note_body_attributes =>{ :body_html => "<div>#{fwd_body}</div>",
                                                              :full_text_html =>"<div>#{fwd_body}</div>"},
                                        :cc_emails => "",
                                        :bcc_emails => "",
                                        :private => "true",
                                        :source => "80",
                                        :to_emails => Faker::Internet.email,
                                        :from_email => "support@#{@account.full_domain}"
                                      },
                   :ticket_status => "",
                   :showing => "notes",
                   :ticket_id => @test_ticket.display_id
                  }
    expect(response.media_type).to be_eql(Mime[:js].to_s)
    fwd_note = @account.tickets.find(@test_ticket.id).notes.last
    fwd_note[:source] == Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["forward_email"]
    response.body.should =~ /The ticket has been successfully forwarded/
  end
  
end