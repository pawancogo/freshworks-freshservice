require 'spec_helper'

describe Support::NotesController do
  include TicketHelper
  include Itil::ItilModuleHelper
  include AttachmentHelper

  setup :activate_authlogic

  before_all do
    @user = add_new_user(@account,{:active => true})
  end

  before(:each) do
    log_in(@user)
  end

  it "dept head can create note if requester company and dept head company are same" do
    department = create_itil_department
    contact1 = add_new_user(@account,{:active => true})
    contact2 = add_new_user(@account, {active: true, department_head: true})
    department.department_users.create!(:user_id => contact1.id)
    department.department_users.create!(:user_id => contact2.id)

    log_in(contact1)
    
    test_ticket = create_ticket({ :requester_id => contact1.id, :status => 2 })
    test_ticket.cc_email = nil
    test_ticket.save(validate: false)

    log_in(contact2)
    Resque.inline = true
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>New note by #{contact1.name} from #{department.name} department </p>"} },
                  :ticket_id => test_ticket.display_id }
    Resque.inline = false
    dept_head_note = @account.tickets.find(test_ticket.id).notes.last
    dept_head_note.user.departments.first.id.should be_eql(department.id)
    dept_head_note.user_id.should be_eql(contact2.id)
    flash[:notice].should eql "The note has been added to your ticket."
  end

  it "any user with manage tickets permission can create note with attachment to any ticket" do
    stub_attachment_virus_check
    log_in(@agent)
    department = create_itil_department
    contact = add_new_user(@account,{:active => true})
    department.department_users.create!(:user_id => contact.id)
    new_agent = add_agent(@account,{:active => 1, :role_ids => @account.role_ids})

    log_in(contact)
    test_ticket = create_ticket({ :requester_id => contact.id, :status => 2 })

    log_in(new_agent)
    Resque.inline = true
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>New note by #{new_agent.name} </p>"},
                                      :attachments =>[{ :resource => Rack::Test::UploadedFile.new('spec/fixtures/files/image4kb.png','image/png')}]
                                    },
                  :ticket_id => test_ticket.display_id }
    Resque.inline = false
    note = @account.tickets.find(test_ticket.id).notes.last
    note.user_id.should be_eql(new_agent.id)
    note.notable.requester_id.should be_eql(contact.id)
    flash[:notice].should eql "The note has been added to your ticket."
  end

end
