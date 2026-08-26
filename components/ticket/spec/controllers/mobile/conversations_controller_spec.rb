require_relative '../../spec_helper'

RSpec.describe Helpdesk::ConversationsController do
  include TicketHelper
  include MobileHelper
  include GroupHelper

  before do
    @account.reload
    @test_ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "Convo"}))
    @group = @account.groups.first
    api_login
  end

  it "should send a reply to the ticket" do
    now = (Time.now.to_f*1000).to_i
    cc_email = Faker::Internet.email
    bcc_email = Faker::Internet.email

    post :reply, format: 'json', params: { :showing =>"notes",
                  :ticket_status =>"", 
                  :xhr=>"true", 
                  :helpdesk_note => {:source=>"0", 
                                    :private=>"false", 
                                    :to_emails=>"rachel@freshdesk.com", 
                                    :bcc_emails=>"", 
                                    :cc_emails=>"", 
                                    :from_email=>"support@#{@account.full_domain}",
                                    :note_body_attributes=>{
                                        :body_html=>"<div>#{now}</div>",
                                        :full_text_html=>"<div>#{now}</div>"
                                        } 
                                    }, 
                  :include_bcc =>"on", 
                  :include_cc =>"on", 
                  :reply_email=>{"id"=>"support@#{@account.full_domain}"}, 
                  :ticket_id=>@test_ticket.display_id
                  }
    json_response["server_response"].should be true
    replied_ticket = @account.tickets.find(@test_ticket.id)
    ticket_reply = replied_ticket.notes.last
    ticket_reply.full_text_html.should be_eql("<div>#{now}</div>")
  end

  it "should forward a ticket" do
    now = (Time.now.to_f*1000).to_i
    post :forward, format: 'json', params: { "showing"=>"notes",
                     "ticket_status"=>"", 
                     "xhr"=>"true", 
                     "helpdesk_note"=> { 
                          "source"=>"8", 
                          "private"=>"true", 
                          "to_emails"=>"mgbharath@ymail.co.in,", 
                          "bcc_emails"=>"", 
                          "cc_emails"=>"", 
                          "from_email"=>"support@localhost.freshdesk-dev.com", 
                          "note_body_attributes"=>  { "body_html"=>"<div>#{now}</div>",
                                                     "full_text_html"=>"<div>#{now}</div>"
                                                    }
                                       }, 
                     "include_bcc"=>"on", 
                     "include_cc"=>"on", 
                     "reply_email"=>{"id"=>""}, 
                     "controller"=>"helpdesk/conversations", 
                     "action"=>"forward", 
                     "ticket_id"=>@test_ticket.display_id }
    json_response["server_response"].should be true
    @account.tickets.find(@test_ticket.id).notes.last.full_text_html.should be_eql("<div>#{now}</div>")
  end

  it "should add a private note to a ticket" do
    now = (Time.now.to_f*1000).to_i
    post :note, format: 'json', params: { "showing"=>"notes",
                  "ticket_status"=>"", 
                  "xhr"=>"true", 
                  "helpdesk_note" => {"source"=>"2", 
                                      "private"=>"1", 
                                      "to_emails"=>"sample@samplefd.com, ", 
                                      "note_body_attributes"=> { "body_html"=>"<div>#{now}</div>" }
                                      }, 
                  "controller"=>"helpdesk/conversations", 
                  "action"=>"note", 
                  "ticket_id"=>@test_ticket.display_id 
                }
    json_response["server_response"].should be true
    private_note = @account.tickets.find(@test_ticket.id).notes.last
    private_note.body_html.should be_eql("<div>#{now}</div>")
    private_note.private.should be true
  end
end