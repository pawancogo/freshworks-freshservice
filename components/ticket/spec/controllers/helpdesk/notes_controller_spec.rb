require_relative '../../spec_helper'

describe Helpdesk::NotesController do
  include TicketHelper
  include NoteHelper
  include GroupHelper
  include MobileHelper

  setup :activate_authlogic

  before do
    @account.reload
    @test_ticket = create_ticket({:status => 2 })
    @ticket_note = create_note({:source => @test_ticket.source,
                               :ticket_id => @test_ticket.id,
                               :body => Faker::Lorem.paragraph,
                               :user_id => @agent.id})
    log_in(@agent)
  end

  it "should create a note with notable status and go to index page(show activities)" do
    test_ticket = create_ticket({:status => 2 })
    body = "New note shown on index"
    since = Time.now
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>#{body}</p>"} },
                  :ticket_id => test_ticket.display_id, :post_forums => 1 }
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>#{body}</p>"} },
                  :ticket_id => test_ticket.display_id, :ticket_status => 2 }
    test_ticket.reload
    test_ticket.notes.exclude_source('meta').freshest(@account).last.body.should =~ /#{body}/

    xhr :get, :index, { :v => 1,:ticket_id => test_ticket.display_id, :since_id => test_ticket.notes.first.try(:id) }
    response.body.should =~ /New note shown on index/

  end

  it "should create a note with notable status without note body attributes" do
    test_ticket = create_ticket({:status => 2 })
    body = "New note shown on index"
    post :create, params: { helpdesk_note: { body:body } ,
                  :ticket_id => test_ticket.display_id, :ticket_status => 2 }
    test_ticket.reload
    test_ticket.notes.exclude_source('meta').freshest(@account).last.body.should =~ /#{body}/
    xhr :get, :index, { :v => 1,:ticket_id => test_ticket.display_id, :since_id => test_ticket.notes.first.try(:id) }
    response.should render_template "helpdesk/tickets/_note"
    expect(response.body).to include(body)
  end

  it "should create a note with notable status with note body attributes" do
    test_ticket = create_ticket({ status: 2 })
    body = "New note shown on index"
    post :create, params: { helpdesk_note: { note_body_attributes: { body_html: "<p>#{body}</p>"}, body:body } ,
                            ticket_id: test_ticket.display_id, ticket_status: 2 }
    test_ticket.reload
    test_ticket.notes.exclude_source('meta').freshest(@account).last.body.should =~ /#{body}/
    xhr :get, :index, { v: 1, ticket_id: test_ticket.display_id, since_id: test_ticket.notes.first.try(:id) }
    response.should render_template "helpdesk/tickets/_note"
    expect(response.body).to include(body)
  end

  it " should flash error when note created through email and to email is invalid" do
    test_ticket = create_ticket({:status => 2 })
    body = "New note shown on index"
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>#{body}</p>"}, source: 6},
                  :ticket_id => test_ticket.display_id, :page => 1 }
    flash[:error].should be_eql(I18n.t('validate_fwd_to_email_msg')) 
  end

  it "should list paginated notes with offset" do
    test_ticket = create_ticket({:status => 2 })
    body = "New note shown on index"
    (1..35).each do |note_num|
    post :create, params: { :helpdesk_note => {:body_html => "<p>#{body} #{note_num}</p>"} ,
                  :ticket_id => test_ticket.display_id, :ticket_status => 2 }
    end
    test_ticket.reload
    ticket_notes = test_ticket.notes.exclude_source('meta').freshest(@account)
    ticket_notes.size.should be_eql(35)
    xhr :get, :index, { :v => 2,:ticket_id => test_ticket.display_id, :offset => 3  }
    fourth_note_body = ticket_notes[4].body
    thirty_third_note_body = ticket_notes[33].body
    expect(response.body).to include(fourth_note_body)
    expect(response.body).to include(thirty_third_note_body)
  end

  it "should go to index page(show activities) for xml format" do
    test_ticket = create_ticket({:status => 2 })
    body = "New note shown on index"
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>#{body}</p>"}, source: 6 ,:to_emails => "#{@agent.email}"},
                  :ticket_id => test_ticket.display_id, :page => 1 }
    test_ticket.reload
    test_ticket.notes.exclude_source('meta').freshest(@account).last.body.should =~ /#{body}/

    get :index, params: { :v => 2, :ticket_id => test_ticket.display_id }, :format => "xml"
    response.body.should =~ /New note shown on index/

  end

   it "should create note even when create article fails" do
    allow_any_instance_of(Helpdesk::KbaseArticles).to receive(:create_article_from_note).and_raise(StandardError.new('error'))
    test_ticket = create_ticket({:status => 2, :source => 2 })
    body = "New note shown on index"                                       
    post :create, params: { :helpdesk_note => { :cc_emails => ["kbase@#{@account.full_domain}"],
                                      :note_body_attributes => {:body_html => "<p>#{body}</p>"},
                                      :from_email => "support@#{@account.full_domain}",
                                      :to_emails => "#{@agent.email}",
                                      :source => "0",
                                      :bcc_emails => ""},
                  :ticket_id => test_ticket.display_id }
    test_ticket.reload
    test_ticket.notes.exclude_source('meta').freshest(@account).last.body.should =~ /#{body}/
   end

  it "should create note even when create article fails with Exception" do
    allow_any_instance_of(Helpdesk::NotesController).to receive(:create_article).and_raise(StandardError.new('error'))
    test_ticket = create_ticket({ status: 2, source: 2 })
    body = "New note shown on index"
    post :create, params: { helpdesk_note: { cc_emails: ["kbase@#{@account.full_domain}"],
                                                note_body_attributes: { body_html: "<p>#{body}</p>" },
                                                from_email: "support@#{@account.full_domain}",
                                                to_emails: "#{@agent.email}",
                                                source: "0",
                                                bcc_emails: ""},
                            ticket_id: test_ticket.display_id }
    test_ticket.reload
    test_ticket.notes.exclude_source('meta').freshest(@account).last.body.should =~ /#{body}/
  end

  it "should create note even when email id is not present" do
    test_ticket = create_ticket({ status: 2, source: 2 })
    body = "New note shown on index"
    allow_any_instance_of(Helpdesk::Note).to receive(:to_emails).and_return('')
    post :create, params: { helpdesk_note: { cc_emails: [""],
                                             note_body_attributes: { body_html: "<p>#{body}</p>" },
                                             from_email: "",
                                             to_emails: "",
                                             source: "0",
                                             bcc_emails: ""},
                            ticket_id: test_ticket.display_id }
    test_ticket.reload
    test_ticket.notes.exclude_source('meta').freshest(@account).last.body.should =~ /#{body}/
  end

  it "should create note even when kbase email not exists" do
    test_ticket = create_ticket({ status: 2, source: 2 })
    body = "New note shown on index"
    post :create, params: { helpdesk_note: { cc_emails: ["base@#{@account.full_domain}"],
                                             note_body_attributes: { body_html: "<p>#{body}</p>" },
                                             from_email: "support@#{@account.full_domain}",
                                             to_emails: "#{@agent.email}",
                                             source: "0",
                                             bcc_emails: ""},
                            ticket_id: test_ticket.display_id }
    test_ticket.reload
    test_ticket.notes.exclude_source('meta').freshest(@account).last.body.should =~ /#{body}/
  end

   it "should redirect when creation of ticket fails" do
    allow_any_instance_of(Helpdesk::Note).to receive(:save_note).and_return(false)
    test_ticket = create_ticket({:status => 2, :source => 1 })
    body = "New note shown on index"
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>#{body}</p>"} },
                  :ticket_id => test_ticket.display_id }
    test_ticket.reload
    test_ticket.notes.count.should eq(0)
    expect(response.status).to eql(302)
   end

   it "should fetch agents autocomplete" do
    test_ticket = create_ticket({:status => 2, :source => 1 })
    get :agents_autocomplete, params: { :ticket_id => test_ticket.display_id }
    response.body.should =~ /#{@agent.name}/
    response.body.should =~ /#{@agent.email}/
   end

  it "should create a note and go to index page(show activities)" do
    test_ticket = create_ticket({:status => 2 })
    body = "New note shown on index"
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>#{body}</p>"} },
                  :ticket_id => test_ticket.display_id }

    test_ticket.reload
    test_ticket.notes.exclude_source('meta').freshest(@account).last.body.should =~ /#{body}/

    get :index, params: { v: 2, ticket_id: test_ticket.display_id, human:true }, format: "json"
    response.body.should =~ /New note shown on index/

  end

  it "should create a note and go to index page(show activities) with xhr request" do
    test_ticket = create_ticket({:status => 2 })
    body = "New note shown on index"

    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>#{body}</p>"} },
                  :ticket_id => test_ticket.display_id, :showing => "activities", :since_id => "-1" }

    test_ticket.notes.exclude_source('meta').freshest(@account).last.body.should =~ /#{body}/
    xhr :get, :index, { :v => 2, :ticket_id => test_ticket.display_id }
    response.body.should =~ /New note shown on index/
    response.should render_template "helpdesk/tickets/show/_conversations"
  end

  it "should create a note with RabbitMQ enabled" do
    RabbitMq::Keys::NOTE_SUBSCRIBERS = ["auto_refresh"]
    RABBIT_MQ_ENABLED = true
    allow_any_instance_of(Account).to receive(:rabbit_mq_exchange).and_return([])
    allow_any_instance_of(Array).to receive(:publish).and_return(true)

    test_ticket = create_ticket({:status => 2 })
    now = (Time.now.to_f*1000).to_i
    post :create, params: { :helpdesk_note => { :note_body_attributes => {:body_html => "<p>#{now}</p>"} },
                  :ticket_id => test_ticket.display_id, :showing => "activities", :since_id => "-1" }

    test_ticket.notes.exclude_source('meta').freshest(@account).last.body.should =~ /#{now}/
    
    RABBIT_MQ_ENABLED = false
  end

  it "should edit a note " do
    test_ticket = create_ticket({:status => 2 })
    body = Faker::Lorem.paragraph
    ticket_note = create_note({:source => test_ticket.source,
                               :ticket_id => test_ticket.id,
                               :body => body,
                               :user_id => @agent.id})
    get :edit, params: { :ticket_id => test_ticket.display_id, :id => ticket_note.id }
    response.body.should =~ /#{body}/
    response.should render_template "helpdesk/notes/_edit_note"
  end

  it "should edit a note if note body is empty" do
    test_ticket = create_ticket({status: 2 })
    body = Faker::Lorem.paragraph
    ticket_note = create_note({source: test_ticket.source,
                               ticket_id: test_ticket.id,
                               body: body,
                               user_id: @agent.id})
    ticket_note.note_body = nil
    get :edit, params: { ticket_id: test_ticket.display_id, id: ticket_note.id }
    response.should render_template "helpdesk/notes/_edit_note"
  end

  it "should not edit a note if current user is not agent " do
    test_ticket = create_ticket({ status: 2 })
    body = Faker::Lorem.paragraph
    allow_any_instance_of(User).to receive(:try).and_return(false)
    ticket_note = create_note({source: test_ticket.source,
                               ticket_id: test_ticket.id,
                               body: body,
                               user_id: @agent.id})
    get :edit, params: { ticket_id: test_ticket.display_id, id: ticket_note.id }
    expect(response.body).to match(%r{<html><body>You are being <a href="http://localhost\.freshgenie\.com/support/login">redirected</a>.</body></html>})
  end

  it "should update a note " do
    test_ticket = create_ticket({:status => 2 })
    body = Faker::Lorem.paragraph
    ticket_note = create_note({:source => test_ticket.source,
                               :ticket_id => test_ticket.id,
                               :body => body,
                               :user_id => @agent.id})

    updated_note_body = "Edited Note - #{Faker::Lorem.paragraph}"
    post :update, params: { helpdesk_note: {source: @test_ticket.source,
                                    note_body_attributes: { body_html: updated_note_body,
                                                               id: @ticket_note.note_body.id}},
                                    id: @ticket_note.id,
                                    ticket_id: @test_ticket.display_id }
    @test_ticket.reload
    flash[:notice].should eql("The note has been updated.")
    @test_ticket.notes.last.body.should eql(updated_note_body)
  end

  it "should update a note if note_body_attributes not passed in parameter" do
    updated_note_body = @test_ticket.notes.last.body
    post :update, params: { helpdesk_note: {source: @test_ticket.source,
                                               note_body_attributes: {}},
                            id: @ticket_note.id,
                            ticket_id: @test_ticket.display_id }
    @test_ticket.reload
    flash[:notice].should eql("The note has been updated.")
    @test_ticket.notes.last.body.should eql(updated_note_body)
  end

  it 'Should not update the note if note type param is passed' do
    test_ticket = create_ticket({ status: 2 })
    body = Faker::Lorem.paragraph
    ticket_note = create_note({source: test_ticket.source,
                               ticket_id: test_ticket.id,
                               body: body,
                               user_id: @agent.id,
                               private: '1'
                              })
    updated_note_body = "Edited Note - #{Faker::Lorem.paragraph}"
    post :update, params: { helpdesk_note: { source: test_ticket.source,
                                  private: '0',
                                  note_body_attributes: { body_html: updated_note_body,
                                                          id: ticket_note.id
                                                        }},
                                  id: ticket_note.id,
                                  ticket_id: test_ticket.display_id }
    flash[:error].should eql(I18n.t('validation.suspicious_activity'))
  end

  it 'Should not update the note if note type param is passed returns js format error' do
    test_ticket = create_ticket({ status: 2 })
    body = Faker::Lorem.paragraph
    ticket_note = create_note({source: test_ticket.source,
                               ticket_id: test_ticket.id,
                               body: body,
                               user_id: @agent.id,
                               private: '1'
                              })
    updated_note_body = "Edited Note - #{Faker::Lorem.paragraph}"
    post :update, params: { helpdesk_note: { source: test_ticket.source,
                                             private: '0',
                                             note_body_attributes: { body_html: updated_note_body,
                                                                     id: ticket_note.id
                                             }},
                            id: ticket_note.id,
                            ticket_id: test_ticket.display_id }, format: 'js'
    flash[:error].should eql(I18n.t('validation.suspicious_activity'))
  end

  it "should not update a note without source or ID" do
    now = (Time.now.to_f*1000).to_i
    updated_note_body = "#{now} - Edited Note - #{Faker::Lorem.paragraph}"
    post :update, :format => 'json', params: { :helpdesk_note => {:source => "",
                                    :note_body_attributes => { :body_html => updated_note_body,
                                                               :id => ""}},
                                    :id => @ticket_note.id,
                                    :ticket_id => @test_ticket.display_id }
    @test_ticket.reload
    expect(json_response["errors"]).to include("Source can't be blank, Source is not a number and Source is not included in the list")
    @test_ticket.notes.last.body.should_not eql(updated_note_body)
  end

  it "should destroy a note " do
    test_ticket = create_ticket({:status => 2 })
    body = Faker::Lorem.paragraph
    ticket_note = create_note({:source => test_ticket.source,
                               :ticket_id => test_ticket.id,
                               :body => body,
                             :user_id => @agent.id})
    test_ticket.notes.last.body.should be_eql(body)
    post :destroy, params: { :id => ticket_note.id, :ticket_id => test_ticket.display_id }
    test_ticket.notes.last.deleted.should be_eql(true)
  end

  it "should restore a note " do
    test_ticket = create_ticket({:status => 2 })
    body = Faker::Lorem.paragraph
    ticket_note = create_note({:source => test_ticket.source,
                               :ticket_id => test_ticket.id,
                               :body => body,
                             :user_id => @agent.id})
    test_ticket.notes.last.body.should be_eql(body)
    post :destroy, params: { :id => ticket_note.id, :ticket_id => test_ticket.display_id }
    test_ticket.notes.last.deleted.should be_eql(true)
    post :restore, params: { :id => ticket_note.id, :ticket_id => test_ticket.display_id }
    test_ticket.notes.last.deleted.should be_eql(false)
  end

  it "should not restore a note when user is not permitted" do
    test_ticket = create_ticket({status: 2 })
    body = Faker::Lorem.paragraph
    ticket_note = create_note({source: test_ticket.source,
                               ticket_id: test_ticket.id,
                               body: body,
                              user_id: @agent.id})
    test_ticket.notes.last.body.should be_eql(body)
    post :destroy, params: { id: ticket_note.id, ticket_id: test_ticket.display_id }
    test_ticket.notes.last.deleted.should be_eql(true)

    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(User).to receive(:privilege?).with(:edit_note).and_return(false)
    post :restore, params: { id: ticket_note.id, ticket_id: test_ticket.display_id }
    flash[:notice].should eql(I18n.t(:'flash.general.access_denied'))
  end

  it "should destroy a note - Mobile format" do
    ticket_note = create_note({:source => @test_ticket.source,
                               :ticket_id => @test_ticket.id,
                               :body => Faker::Lorem.paragraph,
                               :user_id => @agent.id})
    @test_ticket.notes.last.deleted.should eql(false)
    post :destroy, params: { :id => ticket_note.id, :ticket_id => @test_ticket.display_id }, :format => 'mobile'
    @test_ticket.reload
    result = JSON.parse(response.body)
    result["success"].should be true
    @test_ticket.notes.last.deleted.should eql(true)
  end

  it "should destroy a note - Js format" do
    ticket_note = create_note({:source => @test_ticket.source,
                               :ticket_id => @test_ticket.id,
                               :body => Faker::Lorem.paragraph,
                               :user_id => @agent.id})
    @test_ticket.notes.last.deleted.should eql(false)
    post :destroy, params: { :id => ticket_note.id, :ticket_id => @test_ticket.display_id }, :format => 'js'
    @test_ticket.reload
    @test_ticket.notes.last.deleted.should eql(true)
  end

  it "should add a KBase article of ticket" do
   test_ticket = create_ticket({:status => 2 })
   now = (Time.now.to_f*1000).to_i
   post :create , params: { :reply_email => { :id => "support@#{@account.full_domain}"},
                   :helpdesk_note => { :cc_emails => ["kbase@#{@account.full_domain}"], 
                                       :note_body_attributes => {:body_html => "<div>#{now}</div>",
                                                                 :full_text_html => "<div>#{now}</div>"},
                                       :private => "0",
                                       :source => "0",
                                       :to_emails => "#{@agent.email}",
                                       :from_email => "support@#{@account.full_domain}",
                                       :bcc_emails => ""
                                      },
                   :ticket_status => "",
                   :ticket_id => test_ticket.display_id,
                   :since_id => "-1",
                   :showing => "activites"
                 } 
    @account.solution_articles.find_by(title: test_ticket.subject).should be_an_instance_of(Solution::Article)
  end

  it "user should not be able to edit his notes if he has no edit_note access and edit_note_own access" do
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(User).to receive(:privilege?).with(:edit_note).and_return(false)
    allow_any_instance_of(User).to receive(:privilege?).with(:edit_note_own).and_return(false)

    test_ticket = create_ticket({:status => 2 })
    body = Faker::Lorem.paragraph
    ticket_note = create_note({:source => test_ticket.source,
                               :ticket_id => test_ticket.id,
                               :body => body,
                               :user_id => @agent.id})

    updated_note_body = "Edited Note - #{Faker::Lorem.paragraph}"
    post :update, params: { :helpdesk_note => {:source => @test_ticket.source,
                                    :note_body_attributes => { :body_html => updated_note_body,
                                                               :id => @ticket_note.id}},
                                    :id => @ticket_note.id,
                                    :ticket_id => @test_ticket.display_id }
    @test_ticket.reload
    flash[:notice].should eql(I18n.t(:'flash.general.access_denied'))
    @test_ticket.notes.last.body.should_not =~ /#{updated_note_body}/
  end

  it "should allow agent with group scope to a role with note privilege to update the note" do
    group = create_group(@account)
    role = @account.roles.agent_role
    group_role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
    group_view_agent = add_agent(@account, {user_roles_attributes: group_role_arr, group_id: group.id })
    test_ticket = create_ticket({status: 2 }, group)
    body = Faker::Lorem.paragraph
    ticket_note = create_note({source: test_ticket.source,
                               ticket_id: test_ticket.id,
                               body: body,
                               user_id: @agent.id})
    log_in(group_view_agent)
    current_user = Thread.current[:user]
    current_user.privilege?(:edit_note, ticket_note).should be_eql(true)
  end
  it "should create 1 observer events if forward email" do
    test_ticket = create_ticket({status: 2, source: 1 })
    body = Faker::Lorem.paragraph
    ticket_note = create_note({source: 6,
      ticket_id: test_ticket.id,
      body: body,
      user_id: @agent.id})
    res = ticket_note.safe_send(:update_observer_events)
    expect(res[:reply_sent]).to eq(:sent)
    test_ticket.destroy
  end
  it "should create 2 observer events if not forward emai" do
    test_ticket = create_ticket({status: 2, source: 1 })
    body = Faker::Lorem.paragraph
    ticket_note = create_note({source: 1,
      ticket_id: test_ticket.id,
      body: body,
      user_id: @agent.id})
    res = ticket_note.safe_send(:update_observer_events)
    expect(res[:reply_sent]).to eq(:sent)
    expect(res[:only_reply_sent]).to eq(:sent)
    test_ticket.destroy
  end

  it "should ignore system added public/private notes in customer reply count in reports hash" do
    test_ticket_for_note = create_ticket({status: 2, source: 1, responder_id: @agent.id})
    customer_reply_count = test_ticket_for_note.schema_less_ticket.reports_hash["customer_reply_count"]
    body = Faker::Lorem.paragraph
    create_note({source: 2,
      ticket_id: test_ticket_for_note.id,
      private: false,
      body: body,
      user_id: User.find_by(account_id: @account.id, user_role: User::USER_TYPE_CODE[:system_user]).id})
    test_ticket_for_note.reload
    expect(test_ticket_for_note.schema_less_ticket.reports_hash["customer_reply_count"]).to eq(customer_reply_count)
  ensure
    test_ticket_for_note.destroy
  end

  it "should add agent reply who is also requester of the ticket added replies in customer reply count in reports hash" do
    test_ticket_for_note = create_ticket({status: 2, source: 1, requester_id: @agent.id})
    customer_reply_count = test_ticket_for_note.schema_less_ticket.reports_hash["customer_reply_count"].to_i
    body = Faker::Lorem.paragraph
    create_note({source: 0,
      ticket_id: test_ticket_for_note.id,
      private: false,
      body: body,
      user_id: test_ticket_for_note.requester_id})
    test_ticket_for_note.reload
    expect(test_ticket_for_note.schema_less_ticket.reports_hash["customer_reply_count"]).to eq(customer_reply_count + 1)
  ensure
    test_ticket_for_note.destroy
  end

  it "should count customer added public notes in customer reply count in reports hash" do
    test_ticket_for_note = create_ticket({status: 2, source: 1, responder_id: @agent.id})
    customer_reply_count = test_ticket_for_note.schema_less_ticket.reports_hash["customer_reply_count"].to_i
    body = Faker::Lorem.paragraph
    create_note({source: 2,
      ticket_id: test_ticket_for_note.id,
      private: false,
      body: body,
      user_id: test_ticket_for_note.requester_id})
    test_ticket_for_note.reload
    expect(test_ticket_for_note.schema_less_ticket.reports_hash["customer_reply_count"]).to eq(customer_reply_count + 1)
  ensure
    test_ticket_for_note.destroy
  end

  it "should not add inbound entry in ticket state when system user adds a note" do
    test_ticket_for_note = create_ticket({status: 2, source: 1, responder_id: @agent.id})
    inbound_count_before_note = test_ticket_for_note.ticket_states.inbound_count
    body = Faker::Lorem.paragraph
    create_note({source: 1,
      ticket_id: test_ticket_for_note.id,
      body: body,
      user_id: @agent.id})

    create_note({source: 1,
      ticket_id: test_ticket_for_note.id,
      body: body,
      user_id: User.find_by(account_id: @account.id, user_role: User::USER_TYPE_CODE[:system_user]).id})
    test_ticket_for_note.reload
    expect(test_ticket_for_note.ticket_states.requester_responded_at).to be(nil)
    expect(test_ticket_for_note.ticket_states.inbound_count).to eq(inbound_count_before_note)
    expect(test_ticket_for_note.ticket_states.avg_response_time_by_bhrs).not_to be(nil)
  ensure
    test_ticket_for_note.destroy
  end

  it "should add inbound entry in ticket state when requester adds a note" do
    test_ticket_for_note = create_ticket({status: 2, source: 1 , responder_id: @agent.id})
    inbound_count_before_note = test_ticket_for_note.ticket_states.inbound_count
    body = Faker::Lorem.paragraph

    create_note({source: 1,
      ticket_id: test_ticket_for_note.id,
      body: body,
      user_id: @agent.id})

    create_note({source: 1,
      ticket_id: test_ticket_for_note.id,
      body: body,
      user_id: test_ticket_for_note.requester.id})
    test_ticket_for_note.reload
    expect(test_ticket_for_note.ticket_states.requester_responded_at).not_to be(nil)
    expect(test_ticket_for_note.ticket_states.agent_responded_at).not_to be(nil)
    expect(test_ticket_for_note.ticket_states.inbound_count).to eq(inbound_count_before_note + 1)
    expect(test_ticket_for_note.ticket_states.avg_response_time_by_bhrs).not_to be(nil)
  ensure
    test_ticket_for_note.destroy
  end

  # Access Control Tests for Note Editing
  context 'when account is MSP - Notes operations', account_mode: :msp do
    include ClientHelper
    include WorkspaceHelper
    include ControllerTestHelper

    context 'when msp_client_acl is enabled' do
      before do
        @account.enable_msp_client_acl!
      end

      after do
        @account.clear_msp_client_acl!
      end

      let(:role) { create_role(privilege_list: %w[manage_tickets edit_note]) }
      let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      let(:client) { create_client }
      let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
      let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
      let(:sample_ticket) { create_ticket({workspace_id: client.display_id}) }
      let(:group_id) { nil }
      let(:workspace_info) { [] }

      before do
        login_as(user)
      end

      # Shared examples for note operations
      shared_examples 'successful edit note' do
        let(:note_content) { Faker::Lorem.sentence(word_count: 8) }
        let!(:ticket_note) do
          create_note({
            source: sample_ticket.source,
            ticket_id: sample_ticket.id,
            body: Faker::Lorem.sentence(word_count: 8),
            user_id: user.id
          })
        end

        it 'successfully edits note for accessible ticket' do
          put :update, params: {
            helpdesk_note: {
              source: sample_ticket.source,
              note_body_attributes: {
                body_html: note_content,
                id: ticket_note.note_body.id
              }
            },
            id: ticket_note.id,
            ticket_id: sample_ticket.display_id
          }, format: :json

          expect(response).to have_http_status(:ok)
          sample_ticket.reload
          updated_note = sample_ticket.notes.find(ticket_note.id)
          expect(updated_note.body).to eq(note_content)
        end
      end

      shared_examples 'access denied for edit note' do
        let(:note_content) { Faker::Lorem.sentence(word_count: 8) }
        let!(:ticket_note) do
          create_note({
            source: sample_ticket.source,
            ticket_id: sample_ticket.id,
            body: Faker::Lorem.sentence(word_count: 8),
            user_id: user.id
          })
        end

        before(:each) do
          stub_private_api
        end

        it 'renders access denied for edit note on inaccessible ticket' do
          put :update, params: {
            helpdesk_note: {
              source: sample_ticket.source,
              note_body_attributes: {
                body_html: note_content,
                id: ticket_note.note_body.id
              }
            },
            id: ticket_note.id,
            ticket_id: sample_ticket.display_id
          }, format: :json

          expect(response).to have_http_status(:ok) # Existing code returns ok status code when access is denied
          expect(parsed_response['access_denied']).to eq(true)
        end
      end

      # Shared examples for note scope behaviors
      shared_examples 'note scope behaviors' do
        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          include_examples 'successful edit note'
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:sample_ticket) { create_ticket({ workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'successful edit note'

          context 'when group is not assigned to the tickets' do
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id}) }
            let(:workspace_info) do
              [
                {
                  workspace_id: global_workspace_id,
                  observer_of: [],
                  member_of: [group_id],
                  roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group_id }]
                }
              ]
            end

            include_examples 'access denied for edit note'
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

          include_examples 'successful edit note'

          context 'when responder is not assigned to the tickets' do
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

            include_examples 'access denied for edit note'
          end
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'successful edit note'

          context 'when group is not assigned to the tickets' do
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id}) }

            include_examples 'access denied for edit note'
          end
        end
      end

      shared_examples 'note scope behaviors when user does not have access to client' do
        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          include_examples 'access denied for edit note'
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'access denied for edit note'
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

          include_examples 'access denied for edit note'
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'access denied for edit note'
        end
      end

       describe 'Note Operations' do
         let(:sample_ticket) { create_ticket({workspace_id: client.display_id}) }

         context 'when user has access to all clients' do
           let(:user_role_attributes) do
             [
               { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
             ]
           end

           include_examples 'note scope behaviors'
         end

         context 'when user has access to both specific client and all clients' do
           let(:user_role_attributes) do
             [
               { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
               { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
             ]
           end

           include_examples 'note scope behaviors'
         end

         context "when user has access only to the ticket's client" do
           let(:user_role_attributes) do
             [
               { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
             ]
           end

           include_examples 'note scope behaviors'
         end

         context 'when user has access to a different client' do
           let(:new_client) { create_client }
           let(:sample_ticket) { create_ticket({workspace_id: client.display_id}) }
           let(:user_role_attributes) do
             [
               { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
             ]
           end

           include_examples 'note scope behaviors when user does not have access to client'
         end
       end

       # Test for "edit everyone's notes" privilege
       describe 'Edit everyones notes privilege tests' do
         let(:role_with_edit_everyones_notes) { create_role(privilege_list: %w[manage_tickets edit_note]) }
         let(:role_with_edit_own_notes) { create_role(privilege_list: %w[manage_tickets edit_note_own]) }

         # Shared examples for testing note editing permissions
         shared_examples 'can edit anyones note' do
           let(:note_content) { Faker::Lorem.sentence(word_count: 8) }
           let(:other_user) { add_agent(@account, { role: role_with_edit_own_notes.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
           let!(:other_users_note) do
             create_note({
               source: sample_ticket.source,
               ticket_id: sample_ticket.id,
               body: Faker::Lorem.sentence(word_count: 8),
               user_id: other_user.id
             })
           end

           it 'successfully edits note created by another user' do
             put :update, params: {
               helpdesk_note: {
                 source: sample_ticket.source,
                 note_body_attributes: {
                   body_html: note_content,
                   id: other_users_note.note_body.id
                 }
               },
               id: other_users_note.id,
               ticket_id: sample_ticket.display_id
             }, format: :json

             expect(response).to have_http_status(:ok)
             sample_ticket.reload
             updated_note = sample_ticket.notes.find(other_users_note.id)
             expect(updated_note.body).to eq(note_content)
           end
         end

         shared_examples 'cannot edit others note' do
           let(:note_content) { Faker::Lorem.sentence(word_count: 8) }
           let(:other_user) { add_agent(@account, { role: role_with_edit_everyones_notes.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
           let!(:other_users_note) do
             create_note({
               source: sample_ticket.source,
               ticket_id: sample_ticket.id,
               body: Faker::Lorem.sentence(word_count: 8),
               user_id: other_user.id
             })
           end

           before(:each) do
             stub_private_api
           end

           it 'cannot edit note created by another user' do
             put :update, params: {
               helpdesk_note: {
                 source: sample_ticket.source,
                 note_body_attributes: {
                   body_html: note_content,
                   id: other_users_note.note_body.id
                 }
               },
               id: other_users_note.id,
               ticket_id: sample_ticket.display_id
             }, format: :json

             expect(response).to have_http_status(:forbidden)
             expect(parsed_response['access_denied']).to eq(true)
           end
         end

         shared_examples 'can edit own note' do
           let(:note_content) { Faker::Lorem.sentence(word_count: 8) }
           let!(:own_note) do
             create_note({
               source: sample_ticket.source,
               ticket_id: sample_ticket.id,
               body: Faker::Lorem.sentence(word_count: 8),
               user_id: user.id
             })
           end

           it 'successfully edits own note' do
             put :update, params: {
               helpdesk_note: {
                 source: sample_ticket.source,
                 note_body_attributes: {
                   body_html: note_content,
                   id: own_note.note_body.id
                 }
               },
               id: own_note.id,
               ticket_id: sample_ticket.display_id
             }, format: :json

             expect(response).to have_http_status(:ok)
             sample_ticket.reload
             updated_note = sample_ticket.notes.find(own_note.id)
             expect(updated_note.body).to eq(note_content)
           end
         end

         context 'when user has edit_note privilege (edit everyones notes)' do
           let!(:user) { add_agent(@account, { role: role_with_edit_everyones_notes.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
           let(:user_role_attributes) do
             [
               { role_id: role_with_edit_everyones_notes.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
             ]
           end

           before do
             login_as(user)
           end

           include_examples 'can edit anyones note'
           include_examples 'can edit own note'
         end

         context 'when user has edit_note_own privilege (edit only own notes)' do
           let!(:user) { add_agent(@account, { role: role_with_edit_own_notes.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
           let(:user_role_attributes) do
             [
               { role_id: role_with_edit_own_notes.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
             ]
           end

           before do
             login_as(user)
           end

           include_examples 'cannot edit others note'
           include_examples 'can edit own note'
         end
       end

       # Test for agents with "View tickets" permission (manage_tickets with scope) who can add private notes
       describe 'Agents with view tickets permission adding private notes' do
         let(:role_with_view_tickets) { create_role(privilege_list: %w[manage_tickets reply_ticket]) }

         shared_examples 'can create private note with view permission' do
           let(:note_content) { Faker::Lorem.sentence(word_count: 8) }

           it 'successfully creates private note on accessible ticket' do
             post :create, params: {
               helpdesk_note: {
                 note_body_attributes: {
                   body_html: note_content
                 }
               },
               ticket_id: sample_ticket.display_id
             }

             sample_ticket.reload

             # Get all notes excluding metadata
             user_notes = sample_ticket.notes.exclude_source('meta')
             expect(user_notes).not_to be_empty, "Expected at least one note to be created"

             created_note = user_notes.last
             expect(created_note).not_to be_nil, "Expected created note to exist"
             expect(created_note.body).to eq(note_content)
             expect(created_note.private).to be_truthy
           end
         end

         shared_examples 'cannot create note without access' do
           let(:note_content) { Faker::Lorem.sentence(word_count: 8) }

           before(:each) do
             stub_private_api
           end

           it 'cannot create note on inaccessible ticket' do
             post :create, params: {
               helpdesk_note: {
                 source: sample_ticket.source,
                 note_body_attributes: {
                   body_html: note_content
                 },
                 private: true
               },
               ticket_id: sample_ticket.display_id
             }, format: :json

             expect(response).to have_http_status(:ok) # Existing code returns ok status code when access is denied
             expect(parsed_response['access_denied']).to eq(true)
           end
         end

         context 'when user has view_tickets permission with client access' do
           let!(:user) { add_agent(@account, { role: role_with_view_tickets.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
           let(:user_role_attributes) do
             [
               { role_id: role_with_view_tickets.id, workspace_id: client.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
             ]
           end
           let(:workspace_info) { [] }

           before do
             login_as(user)
           end

           include_examples 'can create private note with view permission'
         end

         context 'when user has view_tickets permission with group access' do
           let!(:user) { add_agent(@account, { role: role_with_view_tickets.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
           let(:sample_ticket) { create_ticket({workspace_id: client.display_id}, group) }
           let(:user_role_attributes) do
             [
               { role_id: role_with_view_tickets.id, workspace_id: client.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:spec_g] }
             ]
           end
           let(:workspace_info) do
             [
               {
                 workspace_id: client.display_id,
                 observer_of: [],
                 member_of: [group.id],
                 roles: [{ role_id: role_with_view_tickets.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group.id }]
               }
             ]
           end

           before do
             login_as(user)
           end

           include_examples 'can create private note with view permission'
         end

         context 'when user has view_tickets permission as assigned agent' do
           let!(:user) { add_agent(@account, { role: role_with_view_tickets.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
           let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }
           let(:user_role_attributes) do
             [
               { role_id: role_with_view_tickets.id, workspace_id: client.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:res] }
             ]
           end

           before do
             login_as(user)
           end

           include_examples 'can create private note with view permission'
         end

         context 'when user has view_tickets permission but no access to ticket' do
           let(:other_client) { create_client }
           let!(:user) { add_agent(@account, { role: role_with_view_tickets.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
           let(:user_role_attributes) do
             [
               { role_id: role_with_view_tickets.id, workspace_id: other_client.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
             ]
           end

           before do
             login_as(user)
           end

           include_examples 'cannot create note without access'
         end
       end
    end
  end
end
