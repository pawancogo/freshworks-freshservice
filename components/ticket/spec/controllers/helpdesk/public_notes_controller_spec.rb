require_relative '../../spec_helper'

describe Public::NotesController do
  include TicketHelper
  include NoteHelper
  include RolesHelper

  setup :activate_authlogic

  before do
    @account.reload
    @test_ticket = create_ticket({ :status => 2 })
  end
  
  it "must add a note when the requester adds a note" do
    access_token = @test_ticket.access_token
    requester_email = @test_ticket.requester.email
    note_description = Faker::Lorem.paragraph
    post :create, params: {
                      :ticket_id => access_token,
                      :requester_email => requester_email,
                      :helpdesk_note => {
                        :note_body_attributes => {
                          :body_html => "<p>#{note_description}</p>"
                        }
                      }
    }
    note = @test_ticket.notes.last
    note.body.should be_eql(note_description)
  end
  
  it "must add a note when cc'd person adds a note" do
    cc_ppl = Faker::Internet.email
    @test_ticket.cc_email = {:cc_emails => [cc_ppl], :fwd_emails => [], :reply_cc => [cc_ppl]}
    @test_ticket.save
    
    access_token = @test_ticket.access_token
    note_description = Faker::Lorem.paragraph
    post :create, params: {
                      :ticket_id => access_token,
                      :requester_email => cc_ppl,
                      :helpdesk_note => {
                        :note_body_attributes => {
                          :body_html => "<p>#{note_description}</p>"
                        }
                      }
    }
    note = @test_ticket.notes.last
    note.body.should be_eql(note_description)
  end
  
  it "must throw an error when a person other than requester or cc'd person adds a note" do
    UserSession.find&.destroy
    random_user = Faker::Internet.email
    access_token = @test_ticket.access_token
    note_description = Faker::Lorem.paragraph
    
    post :create, params: {
                      :ticket_id => access_token,
                      :requester_email => random_user,
                      :helpdesk_note => {
                        :note_body_attributes => {
                          :body_html => "<p>#{note_description}</p>"
                        }
                      }
    }
    expect(@test_ticket.notes.length).to eq(0)
  end

  describe 'pagination for index api' do

    before do
      40.times do
        create_note({ source: @test_ticket.source, ticket_id: @test_ticket.id, body: Faker::Lorem.paragraph, user_id: @agent.id })
      end
    end

    it 'should redirect to login page unless AJAX' do
      access_token = @test_ticket.access_token

      get :index, params: {
        ticket_id: access_token
      }

      expect(response).to be_redirect
    end

    it 'should return old notes in first page' do
      access_token = @test_ticket.access_token

      get :index, params: { ticket_id: access_token }, format: :json

      resp_json = JSON.parse(response.body)
      resp_note = resp_json['public_notes'][0]

      note = @test_ticket.public_notes.first
      note.id.should be_eql(resp_note['note']['id'])
    end

    it 'should return new notes first page' do
      access_token = @test_ticket.access_token

      get :index, params: { ticket_id: access_token, order: 'desc' }, format: :json

      resp_json = JSON.parse(response.body)
      resp_note = resp_json['public_notes'][0]

      note = @test_ticket.public_notes.last
      note.id.should be_eql(resp_note['note']['id'])
    end

    it 'should return 30 notes per page' do
      access_token = @test_ticket.access_token

      get :index, params: { ticket_id: access_token }, format: :json
      resp_json = JSON.parse(response.body)
      resp_json['public_notes'].size.should be_eql(30)
    end

    it 'should return notes based on per page' do
      access_token = @test_ticket.access_token

      get :index, params: { ticket_id: access_token, per_page: 35 }, format: :json

      resp_json = JSON.parse(response.body)
      resp_json['public_notes'].size.should be_eql(35)
    end

    it 'should return notes if agent with no access logged in' do
      restricted_role = create_ticket_restricted_role
      restricted_agent = add_test_agent(@account, { role: restricted_role.id })
      log_in(restricted_agent)

      access_token = @test_ticket.access_token
      @test_ticket.group_id = @account.groups.first.id
      @test_ticket.save

      get :index, params: { ticket_id: access_token }, format: :json

      resp_json = JSON.parse(response.body)
      resp_json['public_notes'].size.should be_eql(30)
      log_in(@agent)
    end
  end
end
