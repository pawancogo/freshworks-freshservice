require_relative '../../spec_helper'
require 'sidekiq/testing'

RSpec.describe Helpdesk::TimeSheetsController do
  include TicketHelper
  include GroupHelper
  include Itil::ItilModuleHelper
  include Redis::TicketsRedis
  include Redis::RedisKeys

  setup :activate_authlogic

  before do
    @account.reload
    @test_ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "Time sheets"}))
    @group = @account.groups.first
    log_in(@agent)
  end

  it "should render the index page" do
    get :index, params: { :ticket_id => @test_ticket.display_id }
    response.should render_template("helpdesk/time_sheets/index")
  end

  it "should render the index page with integrated app" do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    application_id = Integrations::Application.find_by(name: "freshbooks").id
    clear_installed_timesheet_apps
    @account.reload
    stub_request(:post, "https://fresh2027.freshbooks.com/api/2.1/xml-in").to_return(status: 200, body: "\"Accepted\"", headers: {})
    @new_installed_app = FactoryBot.build(:installed_application, application_id: application_id,
                                           account_id: @account.id,
                                           configs: { inputs: { "title" => "Freshbooks",
                                                                "api_url" => "https://fresh2027.freshbooks.com/api/2.1/xml-in",
                                                                "api_key" => "dummytoken",
                                                                "freshbooks_note" => "Freshdesk Ticket # {{ticket.id}}" }
                                           }
    )
    @new_installed_app.save(validate: false)
    test_ticket1 = create_ticket({ status: 2 }, @group)
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                   workable_id: test_ticket1.id,
                                   account_id: @account.id,
                                   billable: 1,
                                   note: "Note for edit")
    time_sheet.save
    integrated_resources = FactoryBot.build(:integrated_resource,
                                             installed_application_id: @new_installed_app.id,
                                             account_id: @account.id,
                                             remote_integratable_id: 37707917,
                                             local_integratable_id: time_sheet.id,
                                             local_integratable_type: "Helpdesk::TimeSheet")
    integrated_resources.save!
    integrated_resources.local_integratable_type = "Helpdesk::TimeSheet"
    integrated_resources.save!
    get :index, params: { ticket_id: test_ticket1.display_id }
    (test_ticket1.time_sheets.first.integrated_resources.count >= 1).should be true
    response.should render_template("helpdesk/time_sheets/index")
  end

  it "should render the index page with time sheets of an agent in xml format" do
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => @test_ticket.id,
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :note => " ")
    time_sheet.save
    get :index, params: { :email => @agent.email }, :format => :xml
    response.header['Content-Type'].should include 'application/xml'
    expect(response.body).to include(@agent.name)
  end

  it "should render the index page with time sheets of an agent in json format" do
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => @test_ticket.id,
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :note => " ")
    time_sheet.save
    get :index, params: { :email => @agent.email }, :format => :json
    response.header['Content-Type'].should include 'application/json'
    expect(response.body).to include(@agent.name)
  end

  it "should render the index page in xml format" do
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => @test_ticket.id,
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :note => "sample note for xml")
    time_sheet.save
    get :index, params: { :ticket_id => @test_ticket.display_id }, format: :xml
    response.header['Content-Type'].should include 'application/xml'
    expect(response.body).to include('time-entries')
    expect(response.body).to include(@agent.name)
  end

  it "should render the index page in json format" do
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => @test_ticket.id,
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :note => "sample note for json")
    time_sheet.save
    get :index, params: { :ticket_id => @test_ticket.display_id }, format: :json
    response.header['Content-Type'].should include 'application/json'
    expect(response.body).to include('time_entry')
    expect(response.body).to include(@agent.name)
  end

  it "should render the add-time form" do
    ticket = create_ticket
    get :new, params: { :ticket_id => ticket.display_id }
    response.should render_template "helpdesk/time_sheets/new"
  end

  it "should create a new timer" do
    now = (Time.now.to_f*1000).to_i
    ticket = create_ticket
    post :create, params: { :time_entry => {
                                   workable_id: ticket.id,
                                   user_id: @agent.id,
                                   hhmm: "1:30",
                                   billable: "1",
                                   executed_at: DateTime.now.strftime("%d %b, %Y"),
                                   timer_running: 1,
                                   note: "#{now}"},
                            _: "",
                            ticket_id: ticket.display_id
                            }
    @test_timesheet = @account.time_sheets.find_by(workable_id: ticket.id)
    @test_timesheet.note.should be_eql("#{now}")
  end

  context 'Time Entry with Custom fields' do
  	include FormFieldTestHelper

  	def create_custom_fields
    	delete_custom_fields
    	[:bigint, :date, :decimal, :boolean].each { |type| create_custom_field(type) }
    	create_custom_field(:string, { column_name: 'cf_blob01' })
    	create_custom_field(:text, { column_name: 'cf_blob02' })
  	end

  	def timesheet_form_setup
    	Account.current.time_sheet_form.destroy if Account.current.time_sheet_form
    	time_sheet_form = Account.current.build_time_sheet_form(name: 'Time Sheet Form'.freeze, fields: FormService::TimeSheetFields.get_default_fields)
    	time_sheet_form.save!
  	end

  	def form
    	Account.current.time_sheet_form
  	end

  	def field_class
    	Helpdesk::TimeSheetFormField
  	end

  	before_all do
  		Account.current.reload
  		timesheet_form_setup
  	end

  	before(:each) do
  		create_custom_fields
  	end

  	it 'should create time entry with custom fields' do
    	ticket = create_ticket
    	custom_fields = {
    	  cf_custom_string: Faker::Name.name,
    	  cf_custom_text: Faker::Lorem.paragraph,
    	  cf_custom_bigint: Faker::Number.number(digits: 10).to_i,
    	  cf_custom_date_date: Date.today.strftime('%d-%m-%Y'),
    	  cf_custom_date_time: '12:00am',
    	  cf_custom_decimal: 99.99,
    	  cf_custom_boolean: 1
    	}
    	post :create, params: { time_entry: {
                        	workable_id: ticket.id,
                        	user_id: @agent.id,
                        	hhmm: '1:30',
                        	billable: '1',
                        	executed_at: DateTime.now.strftime('%d %b, %Y'),
                        	timer_running: 1,
                        	note: "Test Note #{Time.now}",
                        	custom_field: custom_fields
                        },
                    _: '',
                    ticket_id: ticket.display_id
                  }
    	timesheet = @account.time_sheets.find_by(workable_id: ticket.id)
    	expect(timesheet.custom_fields['custom_string']).to eql(custom_fields[:cf_custom_string])
    	expect(timesheet.custom_fields['custom_text']).to eql(custom_fields[:cf_custom_text])
    	expect(timesheet.custom_fields['custom_bigint']).to eql(custom_fields[:cf_custom_bigint])
    	expect(timesheet.custom_fields['custom_date'].strftime("%d-%m-%Y")).to eql(custom_fields[:cf_custom_date_date])
    	expect(timesheet.custom_fields['custom_decimal'].to_f).to eql(custom_fields[:cf_custom_decimal])
    	expect(timesheet.custom_fields['custom_boolean']).to eql(custom_fields[:cf_custom_boolean].to_s.to_bool)
  	end

  	it 'Should update time entry with custom fields' do
    	ticket = create_ticket
    	time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                                workable_id: ticket.id,
                                                account_id: @account.id,
                                                billable: 1,
                                                note: 'Note for edit',
                                                custom_field: {
                                                  cf_custom_string: Faker::Name.name,
                                                  cf_custom_bigint: Faker::Number.number(digits: 10).to_i
                                                }
                                    	)
    	time_sheet.save
    	edit_custom_fields = {
      		cf_custom_string: Faker::Name.name,
      		cf_custom_bigint: Faker::Number.number(digits: 10).to_i,
    	}
    	put :update, params: { time_entry: {
                                  user_id: @agent.id,
                                  hhmm: '1:30',
                                  billable: '1',
                                  executed_at: DateTime.now.strftime('%d %b, %Y'),
                                  timer_running: 1,
                                  note: "Test Note #{Time.now}",
                                  custom_field: edit_custom_fields
                                },
                    _: '',
                    id: time_sheet.id
                 }
    	time_sheet = @account.time_sheets.find_by(workable_id: ticket.id)
    	expect(time_sheet.custom_fields['custom_string']).to eql(edit_custom_fields[:cf_custom_string])
    	expect(time_sheet.custom_fields['custom_bigint']).to eql(edit_custom_fields[:cf_custom_bigint])
  	end

    it 'should store custom fields in central_changes in the expected format when timesheet custom fields are updated' do
      expected_custom_fields = [{ name: 'customboolean', value: [true, 'none'], api_name: 'custom_boolean'}, { name: 'My test custom dropdown', value: ['First choice', 'Second choice'], api_name: 'my_test_custom_dropdown'}, { name: 'custombigint', value: ['none', 1234567], api_name: 'custom_bigint'}]
      ticket = create_ticket
      create_opts = { label: 'My test custom dropdown', name: 'cf_my_test_custom_dropdown', choices: ([{ id: '1', value: 'First choice', position: 1 }, { id: '2', value: 'Second choice', position: 2 }]) }
      create_custom_field(:dropdown, create_opts)
      time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
        workable_id: ticket.id,
        account_id: @account.id,
        billable: 1,
        note: 'Note for edit',
        custom_field: {
          cf_my_test_custom_dropdown: 1,
          cf_custom_boolean: 1
        }
      )
      time_sheet.save
      allow_any_instance_of(Helpdesk::TimeSheetFieldData).to receive(:changes).and_return({cf_boolean01: [true, false], cf_number01: [1, 2], cf_bigint01: [nil, 1234567]}.stringify_keys)
      time_sheet.send(:collect_custom_field_changes)
      central_changes = time_sheet.instance_variable_get(:@central_changes)
      expect(central_changes[:custom_fields]).to match_array(expected_custom_fields)
    end

  	it 'Should throw required field validation error for custom_fields' do
  		reqd_field_name = Faker::Name.name.parameterize.underscore
  		create_custom_field(:text, { name: "cf_#{reqd_field_name}", column_name: 'cf_blob03', required: true, label: reqd_field_name })
  		ticket = create_ticket
  		custom_fields = {
    	  cf_custom_string: Faker::Name.name,
    	  cf_custom_text: Faker::Lorem.paragraph,
    	  cf_custom_bigint: Faker::Number.number(digits: 10).to_i,
    	  cf_custom_date_date: Date.today.strftime('%d-%m-%Y'),
    	  cf_custom_date_time: '12:00am',
    	  cf_custom_decimal: 99.99,
    	  cf_custom_boolean: 1
    	}
    	post :create, params: { time_entry: {
                        	workable_id: ticket.id,
                        	user_id: @agent.id,
                        	hhmm: '1:30',
                        	billable: '1',
                        	executed_at: DateTime.now.strftime('%d %b, %Y'),
                        	timer_running: 1,
                        	note: "Test Note #{Time.now}",
                        	custom_field: custom_fields
                        },
                    _: '',
                    ticket_id: ticket.display_id }, format: 'json'
        expect(response.status).to be(422)
        error_response = JSON.parse(response.body)[reqd_field_name].join
        expect(error_response).to include('Required field missing')
  	end
  end

  context 'Time Entry with Custom fields datetime' do
    include FormFieldTestHelper

    def create_custom_fields
      delete_custom_fields
      [:bigint, :decimal, :boolean].each { |type| create_custom_field(type) }
      create_custom_field(:string, { column_name: 'cf_blob01' })
      create_custom_field(:text, { column_name: 'cf_blob02' })
    end

    def timesheet_form_setup
      Account.current.time_sheet_form.destroy if Account.current.time_sheet_form
      time_sheet_form = Account.current.build_time_sheet_form(name: 'Time Sheet Form'.freeze, fields: FormService::TimeSheetFields.get_default_fields)
      time_sheet_form.save!
    end

    def form
      Account.current.time_sheet_form
    end

    def field_class
      Helpdesk::TimeSheetFormField
    end

    before_all do
      Account.current.reload
      timesheet_form_setup
    end

    before(:each) do
      create_custom_fields
    end

    it 'should create time entry with custom fields datetime' do
      ticket = create_ticket
      custom_fields = {
        cf_custom_string: Faker::Name.name,
        cf_custom_text: Faker::Lorem.paragraph,
        cf_custom_bigint: Faker::Number.number(digits: 10).to_i,
        cf_custom_decimal: 99.99,
        cf_custom_boolean: 1
      }
      post :create, params: { time_entry: {
                          workable_id: ticket.id,
                          user_id: @agent.id,
                          hhmm: '1:30',
                          billable: '1',
                          executed_at: DateTime.now.strftime('%d %b, %Y'),
                          timer_running: 1,
                          custom_field: custom_fields
                        },
                    _: '',
                    ticket_id: ticket.display_id
                  }
      timesheet = @account.time_sheets.find_by(workable_id: ticket.id)
      expect(timesheet.custom_fields['custom_string']).to eql(custom_fields[:cf_custom_string])
      expect(timesheet.custom_fields['custom_text']).to eql(custom_fields[:cf_custom_text])
      expect(timesheet.custom_fields['custom_bigint']).to eql(custom_fields[:cf_custom_bigint])
      expect(timesheet.custom_fields['custom_decimal'].to_f).to eql(custom_fields[:cf_custom_decimal])
      expect(timesheet.custom_fields['custom_boolean']).to eql(custom_fields[:cf_custom_boolean].to_s.to_bool)
    end
  end

  it "should throw error when time_entry save failes in json format" do
    now = (Time.now.to_f*1000).to_i
    ticket = create_ticket
    allow_any_instance_of(Itil::TimeSheet).to receive(:save).and_return(:false)
    post :create, params: { :time_entry => {
                                     :workable_id => ticket.id,
                                     :user_id => @agent.id,
                                     :hhmm => "1:30",
                                     :billable => "1",
                                     :executed_at => DateTime.now.strftime("%d %b, %Y"),
                                     :timer_running => 1,
                                     :note => "#{now}"},
                    :_ => "",
                    :ticket_id => ticket.display_id }, format: :json
    response.body =~ /unprocessable_entity/
  end

  it "should throw error when time_entry save failes in nmobile format" do
    now = (Time.now.to_f*1000).to_i
    ticket = create_ticket
    allow_any_instance_of(Itil::TimeSheet).to receive(:save).and_return(:false)
    post :create, params: { :time_entry => {
                                     :workable_id => ticket.id,
                                     :user_id => @agent.id,
                                     :hhmm => "1:30",
                                     :billable => "1",
                                     :executed_at => DateTime.now.strftime("%d %b, %Y"),
                                     :timer_running => 1,
                                     :note => "#{now}"},
                    :_ => "",
                    :ticket_id => ticket.display_id }, format: :nmobile
    response.body =~ /unprocessable_entity/
  end

   it "should create a new timer with current user id if user details not provided" do
    now = (Time.now.to_f*1000).to_i
    ticket = create_ticket
    post :create, params: { :time_entry => {
                                     :workable_id => ticket.id,
                                     :hhmm => "1:30",
                                     :billable => "1",
                                     :executed_at => DateTime.now.strftime("%d %b, %Y"),
                                     :timer_running => 1,
                                     :note => "#{now}"},
                    :_ => "",
                    :ticket_id => ticket.display_id
                  }
    @test_timesheet = @account.time_sheets.find_by(workable_id: ticket.id)
    @test_timesheet.note.should be_eql("#{now}")
    @test_timesheet.user_id.should be_eql(@agent.id)
   end

  it "should create a new timer with current user id with integration app" do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    application_id = Integrations::Application.find_by(name: "freshbooks").id
    clear_installed_timesheet_apps
    @account.reload
    stub_request(:post, "https://fresh2027.freshbooks.com/api/2.1/xml-in").to_return(status: 200, body: "\"Accepted\"", headers: {})
    @new_installed_app = FactoryBot.build(:installed_application, application_id: application_id,
                                           account_id: @account.id,
                                           configs: { inputs: { "title" => "Freshbooks",
                                                                "api_url" => "https://fresh2027.freshbooks.com/api/2.1/xml-in",
                                                                "api_key" => "dummytoken",
                                                                "freshbooks_note" => "Freshdesk Ticket" }
                                           }
    )
    @new_installed_app.save(validate: false)
    test_ticket1 = create_ticket({ status: 2 }, @group)
    now = (Time.now.to_f * 1000).to_i
    post :create, params: { time_entry: {
       workable_id: test_ticket1.id,
       hhmm: "1:30",
       billable: "1",
       executed_at: DateTime.now.strftime("%d %b, %Y"),
       timer_running: 1,
       note: "#{now}"},
                            _: "",
                            ticket_id: test_ticket1.display_id
    }
    @test_timesheet = @account.time_sheets.find_by(workable_id: test_ticket1.id)
    integrated_resources = FactoryBot.build(:integrated_resource,
                                             installed_application_id: @new_installed_app.id,
                                             account_id: @account.id,
                                             remote_integratable_id: 37707917,
                                             local_integratable_id: @test_timesheet.id,
                                             local_integratable_type: "Helpdesk::TimeSheet")
    integrated_resources.save!
    integrated_resources.local_integratable_type = "Helpdesk::TimeSheet"
    integrated_resources.save!
    (test_ticket1.time_sheets.first.integrated_resources.count >= 1).should be true
    @test_timesheet.note.should be_eql("#{now}")
    @test_timesheet.user_id.should be_eql(@agent.id)
  end

  it "should create a new timer with current user id if user details not provided" do
    now = (Time.now.to_f*1000).to_i
    ticket = create_ticket
    post :create, params: { :time_entry => {
                                     :workable_id => ticket.id,
                                     :hhmm => "1:30",
                                     :billable => "1",
                                     :executed_at => DateTime.now.strftime("%d %b, %Y"),
                                     :timer_running => 1,
                                     :note => "#{now}"},
                    :_ => "",
                    :ticket_id => ticket.display_id
                  }
    @test_timesheet = @account.time_sheets.find_by(workable_id: ticket.id)
    @test_timesheet.note.should be_eql("#{now}")
    @test_timesheet.user_id.should be_eql(@agent.id)
  end

  it "should raise error while creating a new timeer, if ticket id is invalid" do
    now = (Time.now.to_f*1000).to_i
    post :create, params: { :time_entry => {
                                     :user_id => @agent.id,
                                     :hhmm => "1:30",
                                     :billable => "1",
                                     :executed_at => DateTime.now.strftime("%d %b, %Y"),
                                     :timer_running => 1,
                                     :note => "#{now}"},
                    :_ => "",
                    :ticket_id => nil
                  }
      assert_response 404
      response.body.should =~ /The page you were looking for doesn't exist/
  end

  it "should show timer for xml format" do
    ticket = create_ticket
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => ticket.id,
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :note => "")
    time_sheet.save
    get :show, params: { :ticket_id => ticket.display_id, :id => time_sheet.id }, format: :xml
    response.header['Content-Type'].should include 'application/xml'
    expect(response.body).to include(@agent.name)
  end

  it "should show timer for json format" do
    ticket = create_ticket
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            workable_id: ticket.id,
                                            account_id: @account.id,
                                            billable: 1,
                                            note: Faker::Lorem.sentence)
    time_sheet.save
    allow_any_instance_of(Itil::TimeSheet).to receive(:frozen?).and_return(true)
    get :show, params: { :ticket_id => ticket.display_id, :id => time_sheet.id }, format: :json
    response.header['Content-Type'].should include 'application/json'
    expect(response.body).to include(time_sheet.note)
  end

  it "should render the edit timesheet form" do
    ticket = create_ticket
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => ticket.id,
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :note => "")
    time_sheet.save
    get :edit, params: { :ticket_id => ticket.display_id, :id => time_sheet.id }
    response.should render_template "helpdesk/time_sheets/edit"
  end

  it "should render the edit timesheet form with market place apps" do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    application_id = Integrations::Application.find_by(name: "freshbooks").id
    clear_installed_timesheet_apps
    @account.reload
    stub_request(:post, "https://fresh2027.freshbooks.com/api/2.1/xml-in").to_return(status: 200, body: "\"Accepted\"", headers: {})
    @new_installed_app = FactoryBot.build(:installed_application, application_id: application_id,
                                           account_id: @account.id,
                                           configs: { inputs: { "title" => "Freshbooks",
                                                                "api_url" => "https://fresh2027.freshbooks.com/api/2.1/xml-in",
                                                                "api_key" => "dummytoken",
                                                                "freshbooks_note" => "Freshdesk Ticket # {{ticket.id}}" }
                                           }
    )
    @new_installed_app.save(validate: false)
    test_ticket1 = create_ticket({ status: 2 }, @group)
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                   workable_id: test_ticket1.id,
                                   account_id: @account.id,
                                   billable: 1,
                                   note: "Note for edit")
    time_sheet.save
    integrated_resources = FactoryBot.build(:integrated_resource,
                                             installed_application_id: @new_installed_app.id,
                                             account_id: @account.id,
                                             remote_integratable_id: 37707917,
                                             local_integratable_id: time_sheet.id,
                                             local_integratable_type: "Helpdesk::TimeSheet")
    integrated_resources.save!
    integrated_resources.local_integratable_type = "Helpdesk::TimeSheet"
    integrated_resources.save!
    get :edit, params: { ticket_id: test_ticket1.display_id, id: time_sheet.id }
    (test_ticket1.time_sheets.first.integrated_resources.count >= 1).should be true
    response.should render_template "helpdesk/time_sheets/edit"
  end

  it "should edit a timer" do
    now = (Time.now.to_f*1000).to_i
    test_ticket1 = create_ticket({ :status => 2 }, @group)
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => test_ticket1.id,
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :note => "Note for edit")
    time_sheet.save
    @account.time_sheets.find_by(note: "Note for Edit").should be_an_instance_of(Itil::TimeSheet)
    put :update, params: { :time_entry => {  :user_id => @agent.id,
                                     :hhmm => "2:30",
                                     :billable => "1",
                                     :executed_at => "02/25/2014",
                                     :note => "#{now}"},
                    :_ => "",
                    :id => time_sheet.id
                  }
    @account.time_sheets.find_by(note: now).should be_an_instance_of(Itil::TimeSheet)
  end

  it "should edit a timer with marketplace app" do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    application_id = Integrations::Application.find_by(name: "quickbooks").id
    clear_installed_timesheet_apps
    @account.reload
    stub_request(:post, "https://fresh2027.quickbooks.com/api/2.1/xml-in").to_return(status: 200, body: "\"Accepted\"", headers: {})
    @new_installed_app = FactoryBot.build(:installed_application, application_id: application_id,
                                            account_id: @account.id,
                                            configs: { inputs: { "title" => "quickbooks",
                                                                      "api_url" => "https://fresh2027.quickbooks.com/api/2.1/xml-in",
                                                                      "api_key" => "dummytoken",
                                                                      "quickbooks_note" => "Freshdesk Ticket # {{ticket.id}}" }
                                           }
    )
    @new_installed_app.save(validate: false)
    now = (Time.now.to_f * 1000).to_i
    test_ticket1 = create_ticket({ status: 2 }, @group)
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                    workable_id: test_ticket1.id,
                                    account_id: @account.id,
                                    billable: 1,
                                    note: "Note for edit")
    time_sheet.save
    integrated_resources = FactoryBot.build(:integrated_resource,
                                              installed_application_id: @new_installed_app.id,
                                              account_id: @account.id,
                                              remote_integratable_id: 37707917,
                                              local_integratable_id: time_sheet.id,
                                              local_integratable_type: "Helpdesk::TimeSheet")
    integrated_resources.save!
    integrated_resources.local_integratable_type = "Helpdesk::TimeSheet"
    integrated_resources.save!
    @account.time_sheets.find_by(note: "Note for Edit").should be_an_instance_of(Itil::TimeSheet)
    put :update, params: { time_entry: { user_id: @agent.id,
                                              hhmm: "2:30",
                                              billable: "1",
                                              executed_at: "02/25/2014",
                                              note: "#{now}" },
                            _: "",
                            id: time_sheet.id
    }
    (test_ticket1.time_sheets.first.integrated_resources.count >= 1).should be true
    @account.time_sheets.find_by(note: now).should be_an_instance_of(Itil::TimeSheet)
  end

  it "should start a timer" do
    test_ticket2 = create_ticket({ :status => 2 }, @group)
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => test_ticket2.id,
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :timer_running => false,
                                            :note => "Stop Timer")
    time_sheet.save
    put :toggle_timer, params: { :id => time_sheet.id }
    time_sheet.reload
    test_ticket2.time_sheets.first.timer_running.should be_truthy
  end

  it "should stop a timer" do
    test_ticket3 = create_ticket({ :status => 2 }, @group)
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => test_ticket3.id,
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :timer_running => true,
                                            :note => "Stop Timer")
    time_sheet.save
    put :toggle_timer, params: { :id => time_sheet.id }
    test_ticket3.time_sheets.first.timer_running.should be_falsey
  end

  it "should delete a time sheet entry with installation app" do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    application_id = Integrations::Application.find_by(name: "quickbooks").id
    clear_installed_timesheet_apps
    @account.reload
    stub_request(:post, "https://fresh2027.quickbooks.com/api/2.1/xml-in").to_return(status: 200, body: "\"Accepted\"", headers: {})
    @new_installed_app = FactoryBot.build(:installed_application, application_id: application_id,
                                            account_id: @account.id,
                                            configs: { inputs: { "title" => "quickbooks",
                                                                      "api_url" => "https://fresh2027.quickbooks.com/api/2.1/xml-in",
                                                                      "api_key" => "dummytoken",
                                                                      "quickbooks_note" => "Freshdesk Ticket # {{ticket.id}}" }
                                           }
    )
    @new_installed_app.save(validate: false)
    test_ticket1 = create_ticket({ status: 2 }, @group)
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                   workable_id: test_ticket1.id,
                                   account_id: @account.id,
                                   billable: 1,
                                   note: "Note for edit")
    time_sheet.save
    integrated_resources = FactoryBot.build(:integrated_resource,
                                             installed_application_id: @new_installed_app.id,
                                             account_id: @account.id,
                                             remote_integratable_id: 37707917,
                                             local_integratable_id: time_sheet.id,
                                             local_integratable_type: "Helpdesk::TimeSheet")
    integrated_resources.save!
    integrated_resources.local_integratable_type = "Helpdesk::TimeSheet"
    integrated_resources.save!
    test_ticket4 = create_ticket({ status: 2 }, @group)
    delete :destroy, params: { id: time_sheet.id }
    test_ticket4.time_sheets.first.should be_nil
  end

  it "should delete a time sheet entry" do
    test_ticket4 = create_ticket({ :status => 2 }, @group)
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => test_ticket4.id,
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :note => "Note for delete")
    time_sheet.save
    delete :destroy, params: { :id => time_sheet.id }
    test_ticket4.time_sheets.first.should be_nil
  end

  it "should not allow script execution" do
      ticket = create_ticket
      task = create_task({
          :taskable_id => ticket.id,
          :taskable_type => "Helpdesk::Ticket",
          :user_id => @agent.id
        })
      note_content_plain ="alert(#{Faker::Lorem.words(number: 4).join(" ")})"
      note_content_with_tag = "<script>#{note_content_plain}</script>"
      time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                              :workable_id => ticket.id,
                                              :account_id => @account.id,
                                              :billable => 0,
                                              :note =>note_content_with_tag)
      time_sheet.it_task_id = task.id
      time_sheet.save
      time_sheet.note.should be_eql note_content_plain
  end

  it "should delete a time sheet entry for xml format" do
    test_ticket4 = create_ticket({ :status => 2 }, @group)
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => test_ticket4.id,
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :note => "Note for delete")
    time_sheet.save
    delete :destroy, params: { id: time_sheet.id }, format: :xml, as: :json
    response.header['Content-Type'].should include 'application/xml'
    test_ticket4.time_sheets.first.should be_nil
  end

   it "should delete a time sheet entry for mobile format" do
    test_ticket4 = create_ticket({ :status => 2 }, @group)
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => test_ticket4.id,
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :note => "Note for delete")
    time_sheet.save
    delete :destroy, params: { :id => time_sheet.id }, format: :mobile
    response.header['Content-Type'].should include 'application/json'
    test_ticket4.time_sheets.first.should be_nil
  end

  it "should sysnc workflowmax" do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    application_id = Integrations::Application.find_by(name: "workflow_max").id
    clear_installed_timesheet_apps
    @account.reload
    @new_installed_app = FactoryBot.build(:installed_application, application_id: application_id,
                                              :account_id => @account.id,
                                              :configs => { :inputs => { "title" => "Workflow MAX",
                                                            "api_key" => "dummyapikey",
                                                            "account_key" => "dummyapikey",
                                                            "workflow_max_note" => "Freshdesk Ticket # {{ticket.id}}" }
                                                          }
                                              )
    @new_installed_app.save(validate: false)
    test_ticket3 = create_ticket({ :status => 2 }, @group)
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => test_ticket3.id,
                                            :workable_type => "Helpdesk::Ticket",
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :timer_running => true,
                                            :note => "Stop Timer")
    time_sheet.save
    integrated_resources = FactoryBot.build(:integrated_resource,
                                            :installed_application_id => @new_installed_app.id,
                                            :account_id => @account.id,
                                            :remote_integratable_id => 37707917,
                                            :local_integratable_id => time_sheet.id,
                                            :local_integratable_type => "Helpdesk::TimeSheet")
    integrated_resources.save!
    integrated_resources.local_integratable_type = "Helpdesk::TimeSheet"
    integrated_resources.save!
    stub_request(:any, "https://api.workflowmax.com/time.api/update?accountKey=dummyapikey&apiKey=dummyapikey")
    stub_request(:get, "https://api.workflowmax.com/time.api/get/37707917?accountKey=dummyapikey&apiKey=dummyapikey").
      with(
        headers: {
          'Accept'=>'application/xml',
          'Content-Type'=>'application/xml',
          'User-Agent'=>'_ Freshdesk'
        }).
      to_return(status: 200, body: "<Response api-method=\"Get\"><Status>OK</Status><Time><ID>37707917</ID><Job><ID>J000007</ID><Name>JobName</Name></Job><Task><ID>16919971</ID><Name>Onsite Support</Name></Task><Staff><ID>92448</ID><Name>Test team</Name></Staff><Date>2014-11-14T00:00:00</Date><Minutes>14</Minutes><Note>Stop Timer Freshdesk Ticket # INC-#{test_ticket3.id}</Note><Billable>true</Billable></Time></Response>", headers: {})
    put :toggle_timer, params: { :id => time_sheet.id }
    put :toggle_timer, params: { :id => time_sheet.id }
    test_ticket3.time_sheets.first.timer_running.should be_truthy
  end

  it "should sysnc freshbooks" do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    application_id = Integrations::Application.find_by(name: "freshbooks").id
    clear_installed_timesheet_apps
    @account.reload
    stub_request(:post, "https://fresh2027.freshbooks.com/api/2.1/xml-in").to_return(status: 200, body: "\"Accepted\"", headers: {})
    @new_installed_app = FactoryBot.build(:installed_application, application_id: application_id,
                                              :account_id => @account.id,
                                              :configs => { :inputs => { "title" => "Freshbooks",
                                                            "api_url" => "https://fresh2027.freshbooks.com/api/2.1/xml-in",
                                                            "api_key" => "dummytoken",
                                                            "freshbooks_note" => "Freshdesk Ticket # {{ticket.id}}" }
                                                          }
                                              )
    @new_installed_app.save(validate: false)
    test_ticket3 = create_ticket({ :status => 2 }, @group)
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => test_ticket3.id,
                                            :workable_type => "Helpdesk::Ticket",
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :timer_running => true,
                                            :note => "Stop Timer")
    time_sheet.save
    integrated_resources = FactoryBot.build(:integrated_resource,
                                            :installed_application_id => @new_installed_app.id,
                                            :account_id => @account.id,
                                            :remote_integratable_id => 336848,
                                            :local_integratable_id => time_sheet.id,
                                            :local_integratable_type => "Helpdesk::TimeSheet")
    integrated_resources.save!
    integrated_resources.local_integratable_type = "Helpdesk::TimeSheet"
    integrated_resources.save!
    put :toggle_timer, params: { :id => time_sheet.id }
    put :toggle_timer, params: { :id => time_sheet.id }
    test_ticket3.time_sheets.first.timer_running.should be_truthy
  end

  it "should sysnc harvest" do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    application_id = Integrations::Application.find_by(name: "harvest").id
    clear_installed_timesheet_apps
    @account.reload
    stub_request(:post, "https://starimpact.harvestapp.com/daily/update/276244281").to_return(status: 200, body: "", headers: {})
    stub_request(:post, "https://fresh2027.freshbooks.com/api/2.1/xml-in").to_return(status: 200, body: "\"Accepted\"", headers: {})
    @new_installed_app = FactoryBot.build(
                                            :installed_application,
                                            :application_id => application_id,
                                            :account_id => @account.id,
                                            :configs => {
                                              :inputs => {
                                                "title" => "Harvest",
                                                "domain" => "starimpact.harvestapp.com",
                                                "harvest_note" => "Freshdesk Ticket # {{ticket.id}}"
                                              }
                                            }
                                          )
    @new_installed_app.transaction do
      @new_installed_app.save!
    end
    user_credentials = FactoryBot.build(:integration_user_credential,
                                              :account_id => @account.id,
                                              :user_id => @agent.id,
                                              :installed_application_id => @new_installed_app.id,
                                              :auth_info => { :username => "vasanth+01@freshdesk.com",
                                                            :password => "VGVzdGluZ0AxMjM="
                                                          }
                                              )
    user_credentials.transaction do
            user_credentials.save(validate: false)
    end

    test_ticket3 = create_ticket({ :status => 2 }, @group)
    time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                            :workable_id => test_ticket3.id,
                                            :workable_type => "Helpdesk::Ticket",
                                            :account_id => @account.id,
                                            :billable => 1,
                                            :timer_running => true,
                                            :note => "Stop Timer")
    time_sheet.save
    integrated_resources = FactoryBot.build(:integrated_resource,
                                            :installed_application_id => @new_installed_app.id,
                                            :account_id => @account.id,
                                            :remote_integratable_id => 276244281,
                                            :local_integratable_id => time_sheet.id,
                                            :local_integratable_type => "Helpdesk::TimeSheet")
    integrated_resources.save!
    integrated_resources.local_integratable_type = "Helpdesk::TimeSheet"
    integrated_resources.save!
    put :toggle_timer, params: { :id => time_sheet.id }
    put :toggle_timer, params: { :id => time_sheet.id }
    test_ticket3.time_sheets.first.timer_running.should be_truthy
  end

  describe "Activities Test" do

    before do
      @account.reload
      ticket = create_ticket
      @time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                              :workable_id => ticket.id,
                                              :account_id => @account.id,
                                              :billable => 1,
                                              :note => Faker::Lorem.words(number: 4).join(" "))
      @time_sheet.save
    end

    it "update the timesheet" do
      agent = add_test_agent(@account)
      @time_sheet.user_id = agent.id
      @time_sheet.billable = false
      executed_time = Time.zone.now
      executed_time -= executed_time.sec
      @time_sheet.executed_at = executed_time
      time_spent = rand(1000..10000)
      @time_sheet.time_spent = time_spent
      @time_sheet.save!
      job = FreshPipe.jobs[-1]["args"][0]["params"]
      expect(job["central_properties"]["user_id"]).to eq(agent.id)
      expect(job["central_properties"]["billable"]).to eq(false)
      expect(job["central_properties"]["time_spent"]).to eq(time_spent)
      expect(Time.zone.parse(job["central_properties"]["executed_at"]).to_s).to eq(executed_time.to_s)
    end

    it "making non-billable timesheet to billable" do
      ticket = create_ticket
      time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                              :workable_id => ticket.id,
                                              :account_id => @account.id,
                                              :billable => 0,
                                              :note => Faker::Lorem.words(number: 4).join(" "))
      time_sheet.save
      time_sheet.update_attribute(:billable,1)
      job = FreshPipe.jobs[-1]["args"][0]["params"]
      expect(job["central_properties"]["billable"]).to eq(true)
    end

    it 'transforms billable field value from false to none in changes' do
      changes = {
        billable: [true, false]
      }
      result = @time_sheet.parse_model_changes(changes)
      expect(result[:billable]).to eql([true, 'none'])
    end

    it "updating the hours" do
      ticket = create_ticket
      time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                              :workable_id => ticket.id,
                                              :account_id => @account.id,
                                              :billable => 0,
                                              :note => Faker::Lorem.words(number: 4).join(" "))
      time_sheet.save
      time_spent = rand(1000..10000)
      time_sheet.update_attribute(:time_spent,time_spent)
      job = FreshPipe.jobs[-1]["args"][0]["params"]
      expect(job["central_properties"]["time_spent"]).to eq(time_spent)
    end

    it "updating the executed_at time" do
      ticket = create_ticket
      time_sheet = FactoryBot.build(:time_sheet, user_id: @agent.id,
                                              :workable_id => ticket.id,
                                              :account_id => @account.id,
                                              :billable => 0,
                                              :note => Faker::Lorem.words(number: 4).join(" "))
      time_sheet.save
      executed_at = Time.zone.now
      executed_at -= executed_at.sec
      time_sheet.update_attribute(:executed_at,executed_at)
      job = FreshPipe.jobs[-1]["args"][0]["params"]
      expect(Time.zone.parse(job["central_properties"]["executed_at"])).to eq(executed_at.to_s)
    end
  end

  #Agent Deactivation
  it "Agent name of the time sheet should be name with deactivated sign" do
    user = add_test_agent(@account)
    now = (Time.now.to_f*1000).to_i
    ticket = create_ticket
    time_sheet = FactoryBot.build(:time_sheet, user_id: user.id, workable_id: ticket.id, account_id: @account.id, billable: 1, note: " ")
    time_sheet.save
    user.deleted = true
    user.save
    time_sheet.reload
    get :show, params: { ticket_id: ticket.display_id, id: time_sheet.id }, format: :json
    expect(response.body).to include("#{user.name}")
    expect(time_sheet.user.deactivated_name).to be_eql("#{time_sheet.user.name} (#{I18n.t("js_translations.deactivation.deactivated")})")
    user.destroy
  end

  def clear_installed_timesheet_apps
    Integrations::TimeSheetsSync.applications.each do |app_name|
      inst_apps = @account.installed_applications.with_name(app_name)
      inst_apps.each { |app| app.destroy }
    end
  end

  describe 'Integrations::TimeSheetsSync' do
    describe '#update' do
      let(:time_entry) { double('time_entry') }
      let(:user) { double('user') }

      context 'when time_entry is present' do
        it 'processes all installed applications' do
          freshbooks_app = double('installed_app')
          allow(Account.current).to receive(:installed_applications).and_return(double('relation'))
          allow(Account.current.installed_applications).to receive(:with_name).with('freshbooks').and_return([freshbooks_app])
          allow(Account.current.installed_applications).to receive(:with_name).with('workflow_max').and_return([])
          allow(Account.current.installed_applications).to receive(:with_name).with('harvest').and_return([])
          allow(Account.current.installed_applications).to receive(:with_name).with('quickbooks').and_return([])

          expect(Integrations::TimeSheetsSync).to receive(:send).with('freshbooks', freshbooks_app, time_entry, user)

          Integrations::TimeSheetsSync.update(time_entry, user)
        end
      end

      context 'when time_entry is blank' do
        it 'skips processing when time_entry is blank' do
          allow(Account.current).to receive(:installed_applications).and_return(double('relation'))
          allow(Account.current.installed_applications).to receive(:with_name).and_return([double('installed_app')])

          expect(Integrations::TimeSheetsSync).not_to receive(:send)

          Integrations::TimeSheetsSync.update(nil, user)
        end
      end
    end

    describe '#freshbooks' do
      let(:inst_app) { double('installed_app') }
      let(:timeentry) { double('timeentry', timer_running: false) }
      let(:integrated_resource) { double('integrated_resource') }
      let(:user) { double('user') }

      context 'when api_url is nil (v2 freshbooks)' do
        it 'calls update_v2_freshbooks' do
          allow(timeentry).to receive(:integrated_resources).and_return(double('relation'))
          allow(timeentry.integrated_resources).to receive(:find_by).and_return(integrated_resource)
          allow(inst_app).to receive(:configs).and_return({ inputs: { 'api_url' => nil } })

          expect(Integrations::TimeSheetsSync).to receive(:update_v2_freshbooks).with(inst_app, timeentry, integrated_resource)

          Integrations::TimeSheetsSync.freshbooks(inst_app, timeentry, user)
        end
      end

      context 'when api_url is present (v1 freshbooks)' do
        it 'processes v1 freshbooks with API URL' do
          workable = double('workable')
          allow(workable).to receive(:to_liquid).and_return({ 'id' => 123 })

          allow(timeentry).to receive(:integrated_resources).and_return(double('relation'))
          allow(timeentry.integrated_resources).to receive(:find_by).and_return(integrated_resource)
          allow(timeentry).to receive(:workable).and_return(workable)
          allow(timeentry).to receive(:hours).and_return(2.5)
          allow(timeentry).to receive(:note).and_return('Test note')
          allow(integrated_resource).to receive(:remote_integratable_id).and_return('12345')
          allow(inst_app).to receive(:configs).and_return({
            inputs: {
              'api_url' => 'https://test.freshbooks.com/api/2.1/xml-in',
              'api_key' => 'test_key',
              'freshbooks_note' => 'Ticket {{ticket.id}}'
            }
          })

          expect(Integrations::TimeSheetsSync).to receive(:hrp_request)

          Integrations::TimeSheetsSync.freshbooks(inst_app, timeentry, user)
        end
      end
    end

    describe '#quickbooks' do
      let(:inst_app) { double('installed_app') }
      let(:timeentry) { double('timeentry') }
      let(:integrated_resource) { double('integrated_resource') }
      let(:user) { double('user') }

      context 'when integrated_resource is present and timeactivity is enabled' do
        it 'processes quickbooks timesheet update' do
          allow(timeentry).to receive(:integrated_resources).and_return(double('relation'))
          allow(timeentry.integrated_resources).to receive(:find_by).and_return(integrated_resource)
          allow(integrated_resource).to receive(:remote_integratable_id).and_return('67890')
          allow(timeentry).to receive(:hours).and_return(3.25)
          allow(inst_app).to receive(:configs).and_return({
            inputs: {
              'company_id' => 'test_company',
              'oauth_token' => 'test_token'
            }
          })

          allow(Integrations::TimeSheetsSync).to receive(:is_timeactivity_disabled?).with(inst_app).and_return(false)
          allow(Integrations::TimeSheetsSync).to receive(:quickbooks_params).and_return({ domain: 'test.com' })
          allow(Integrations::TimeSheetsSync).to receive(:quickbooks_fetch_timeentry).and_return({
            'hours' => 2,
            'minutes' => 30,
            'Description' => 'Test description'
          })
          allow(Integrations::TimeSheetsSync).to receive(:hrp_request).and_return({ status: 200 })

          expect(Integrations::TimeSheetsSync).to receive(:quickbooks_fetch_timeentry).with(inst_app, '67890')
          expect(Integrations::TimeSheetsSync).to receive(:hrp_request)

          Integrations::TimeSheetsSync.quickbooks(inst_app, timeentry, user)
        end
      end
    end

    describe '#workflowmax_timesheet_update_by_oauth' do
      let(:inst_app) { double('installed_app') }
      let(:timeentry) { double('timeentry') }
      let(:integrated_resource) { double('integrated_resource') }

      it 'creates new instance and calls update method' do
        time_sheet_sync_instance = double('time_sheet_sync_instance')
        allow(Integrations::TimeSheetsSync).to receive(:new).and_return(time_sheet_sync_instance)

        expect(time_sheet_sync_instance).to receive(:update_workflowmax_time_entry).with(inst_app, timeentry, integrated_resource)

        Integrations::TimeSheetsSync.send(:workflowmax_timesheet_update_by_oauth, inst_app, timeentry, integrated_resource)
      end
    end

    describe '#hrp_request' do
      let(:params) { { domain: 'test.com', method: 'post' } }
      let(:method) { 'post' }
      let(:operation) { 'TEST_OPERATION' }

      context 'when auth_type is OAuth' do
        it 'processes OAuth authentication' do
          oauth_params = params.merge({ auth_type: 'OAuth', auth_header: 'Bearer token123' })
          hrp_instance = double('http_request_proxy')
          allow(HttpRequestProxy).to receive(:new).and_return(hrp_instance)

          expect(hrp_instance).to receive(:fetch_using_req_params).with(
            { domain: 'test.com', method: 'post', auth_type: 'OAuth' },
            { method: 'post', user_agent: '_', auth_header: 'Bearer token123' }
          ).and_return({ status: 200 })

          result = Integrations::TimeSheetsSync.send(:hrp_request, oauth_params, method, operation)
          expect(result[:status]).to eq(200)
        end
      end

      context 'when auth_type is not OAuth' do
        it 'processes regular authentication' do
          hrp_instance = double('http_request_proxy')
          allow(HttpRequestProxy).to receive(:new).and_return(hrp_instance)

          expect(hrp_instance).to receive(:fetch_using_req_params).with(
            params,
            { method: method, user_agent: '_' }
          ).and_return({ status: 200 })

          result = Integrations::TimeSheetsSync.send(:hrp_request, params, method, operation)
          expect(result[:status]).to eq(200)
        end
      end
    end

    describe '#update_v2_freshbooks' do
      let(:inst_app) { double('installed_app') }
      let(:timeentry) { double('timeentry') }
      let(:integrated_resource) { double('integrated_resource') }

      it 'creates instance and processes v2 freshbooks update' do
        time_sync_instance = double('time_sync_instance')
        allow(Integrations::TimeSheetsSync).to receive(:new).and_return(time_sync_instance)
        allow(timeentry).to receive(:start_time).and_return(Time.zone.now)
        allow(timeentry).to receive(:time_spent).and_return(7200)
        allow(integrated_resource).to receive(:[]).with(:config_data).and_return({
          time_entry: {
            client_id: 'client123',
            project_id: 'project456',
            task_id: 'task789',
            billable: true
          }
        })
        allow(integrated_resource).to receive(:remote_integratable_id).and_return('remote123')
        allow(inst_app).to receive(:configs).and_return({
          inputs: {
            'oauth_token' => 'oauth_token_123',
            'company_id' => 'company_456'
          }
        })

        expect(time_sync_instance).to receive(:check_and_refresh_oauth_token).with(inst_app)
        expect(time_sync_instance).to receive(:get_response_from_freshbooks).with(:update_time_entry, anything).and_return('success')

        Integrations::TimeSheetsSync.send(:update_v2_freshbooks, inst_app, timeentry, integrated_resource)
      end
    end

    describe '#quickbooks_fetch_timeentry' do
      let(:installed_app) { double('installed_app') }
      let(:remote_id) { '12345' }

      it 'fetches quickbooks timeentry' do
        allow(installed_app).to receive(:configs).and_return({
          inputs: {
            'company_id' => 'test_company',
            'oauth_token' => 'test_token'
          }
        })

        expected_params = {
          ssl_enabled: true,
          rest_url: 'v3/company/test_company/timeactivity/12345',
          auth_type: 'OAuth',
          domain: 'https://sandbox-quickbooks.api.intuit.com',
          method: 'get',
          app_name: 'quickbooks',
          auth_header: 'Bearer test_token'
        }

        mock_response = { text: '{"TimeActivity": {"Id": "12345", "hours": 2}}' }

        expect(Integrations::TimeSheetsSync).to receive(:quickbooks_params).with('get', 'v3/company/test_company/timeactivity/12345', 'test_token').and_return(expected_params)
        expect(Integrations::TimeSheetsSync).to receive(:hrp_request).with(expected_params, 'get', 'QUICKBOOKS_UPDATE_REQ').and_return(mock_response)
        expect(Integrations::TimeSheetsSync).to receive(:parse_quickbooks_response).with(mock_response).and_return({ 'Id' => '12345' })

        result = Integrations::TimeSheetsSync.send(:quickbooks_fetch_timeentry, installed_app, remote_id)
        expect(result).to eq({ 'Id' => '12345' })
      end
    end

    describe '#parse_quickbooks_response' do
      it 'parses quickbooks JSON response' do
        response = { text: '{"TimeActivity": {"Id": "12345", "hours": 2, "Description": "Test work"}}' }

        result = Integrations::TimeSheetsSync.send(:parse_quickbooks_response, response)

        expect(result).to eq({
          'Id' => '12345',
          'hours' => 2,
          'Description' => 'Test work'
        })
      end
    end

    describe '#quickbooks_params' do
      let(:method) { 'post' }
      let(:rest_url) { 'v3/company/123/timeactivity' }
      let(:access_token) { 'oauth_token_123' }

      it 'builds quickbooks request parameters' do
        result = Integrations::TimeSheetsSync.send(:quickbooks_params, method, rest_url, access_token)

        expect(result).to eq({
          ssl_enabled: true,
          rest_url: rest_url,
          auth_type: 'OAuth',
          domain: 'https://sandbox-quickbooks.api.intuit.com',
          method: method,
          app_name: 'quickbooks',
          auth_header: 'Bearer oauth_token_123'
        })
      end

      context 'in production environment' do
        it 'uses production quickbooks domain' do
          allow(Rails.env).to receive(:production?).and_return(true)

          result = Integrations::TimeSheetsSync.send(:quickbooks_params, method, rest_url, access_token)

          expect(result[:domain]).to eq('https://quickbooks.api.intuit.com')
        end
      end
    end

    describe '#is_timeactivity_disabled?' do
      let(:inst_app) { double('installed_app') }

      context 'when timeactivity config is present and disabled' do
        it 'returns true when timeactivity is disabled' do
          allow(inst_app).to receive(:configs_timeactivity).and_return('false')

          result = Integrations::TimeSheetsSync.send(:is_timeactivity_disabled?, inst_app)

          expect(result).to be_truthy
        end
      end

      context 'when timeactivity config is present and enabled' do
        it 'returns false when timeactivity is enabled' do
          allow(inst_app).to receive(:configs_timeactivity).and_return('true')

          result = Integrations::TimeSheetsSync.send(:is_timeactivity_disabled?, inst_app)

          expect(result).to be_falsey
        end
      end

      context 'when timeactivity config is not present' do
        it 'returns false when timeactivity config is nil' do
          allow(inst_app).to receive(:configs_timeactivity).and_return(nil)

          result = Integrations::TimeSheetsSync.send(:is_timeactivity_disabled?, inst_app)

          expect(result).to be_falsey
        end
      end
    end
  end

end
