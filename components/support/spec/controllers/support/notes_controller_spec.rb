require 'spec_helper'

RSpec.describe Support::NotesController do
  include TicketHelper
  include GroupHelper

  setup :activate_authlogic

  before_all do
    @user = add_new_user(@account,{:active => true})
  end

  before(:each) do
    log_in(@user)
  end

  describe '#create' do
    context 'when the ticket is not found' do
      it 'raises ActiveRecord::RecordNotFound' do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:find_by_param).and_raise(ActiveRecord::RecordNotFound)
        post :create, params: { ticket_id: Faker::Number.number(digits: 3) }
        assert_response(404)
        expect(response.body).to include("The page you were looking for doesn't exist.")
      end
    end
  end
  # Since being a background job its a false failure

  it "should create a note to the ticket after a customer reply for nmobile format" do
    test_ticket = create_ticket({:requester_id => @user.id, :status => 5 }, create_group(@account, {:name => "Support"}))
    body_html = "<div>New note #{Time.now}</div>"
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => body_html} },
                  :ticket_id => test_ticket.display_id }, format: :nmobile
    response.body.should include "server_response"
    expect(test_ticket.notes.last.note_body.body_html).to be_eql(body_html)
  end

  it "should display appropriate error when create_note fails" do
    test_ticket = create_ticket({:requester_id => @user.id, :status => 5 }, create_group(@account, {:name => "Support"}))
    allow_any_instance_of(Support::NotesController).to receive(:create_note).and_return(nil)
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>New note</p>"} },
                  :ticket_id => test_ticket.display_id }
    flash[:error].should eql I18n.t("flash.tickets.notes.create.failure")
  end

  it "should display all public notes through index" do
    test_ticket = @account.tickets.last
    test_ticket.update(requester_id: @user.id)
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>New note</p>"} },
                  :ticket_id => test_ticket.display_id }
    get 'index' , :format => :json, params: { :ticket_id => test_ticket.display_id, :page => 1 }
    assert_equal 200, response.status
    assert_equal JSON.parse(response.body).size, test_ticket.public_notes.size
  end

  it "should display all public notes through index in nmobile format" do
    test_ticket = @account.tickets.last
    test_ticket.update(requester_id: @user.id)
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>New note</p>"} },
                  :ticket_id => test_ticket.display_id }
    get 'index' , :format => :nmobile, params: { :ticket_id => test_ticket.display_id, :page => 1 }
    assert_equal 200, response.status
    assert_equal JSON.parse(response.body).size, test_ticket.public_notes.size
  end

  it 'should not display all public notes through index if the ticket permission fails' do
    test_ticket = @account.tickets.last
    post :create, params: { helpdesk_note: { note_body_attributes: {body_html: '<p>New note</p>'} },
                  ticket_id: test_ticket.display_id }
    get 'index' , format: :json, params: { ticket_id: test_ticket.display_id, page: 1 }
    assert_equal 302, response.status
  end

  it 'should throw error if the respective ticket is not present in the db' do
    get 'index' , format: :json, params: { ticket_id: Faker::Number.number(digits: 3), page: 1, since_id: Faker::Number.number(digits: 8) }
    assert_response(404)
    expect(JSON.parse(response.body).deep_symbolize_keys).to eq({ errors: { error: 'Record Not Found' } })
  end

  it "should display all public notes through index filtered by since" do
    test_ticket = create_ticket({ requester_id: @user.id, status: 5 }, create_group(@account, { name: 'Support'}))
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>New note</p>"} },
                  :ticket_id => test_ticket.display_id }
    since_note_id = -1
    get 'index' , :format => :json, params: { :ticket_id => test_ticket.display_id, :page => 1, since_id: since_note_id }
    assert_equal 200, response.status
    expect(JSON.parse(response.body).last["note"]["id"]).to be >= since_note_id #assuming created_at and id of notes to be in sync
  end

  it "should display all public notes through index filtered by before" do
    test_ticket = create_ticket({ requester_id: @user.id, status: 5 }, create_group(@account, { name: 'Support'}))
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>New note</p>"} },
                  :ticket_id => test_ticket.display_id }
    before_note_id = 9999999999999
    get 'index' , :format => :json, params: { :ticket_id => test_ticket.display_id, :page => 1, before_id: before_note_id }
    assert_equal 200, response.status
    expect(JSON.parse(response.body).last["note"]["id"]).to be <= before_note_id #assuming created_at and id of notes to be in sync
  end

end
