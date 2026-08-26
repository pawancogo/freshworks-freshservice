require_relative '../../spec_helper'

RSpec.describe Itil::TimeSheetsController do
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper

  setup :activate_authlogic

  let(:ticket){create_ticket}
  let(:release){create_release}
  let(:problem){create_problem}
  let(:change){create_change}

  before(:each) do
    log_in(@agent)
  end

  %W(problem ticket release change).each do |module_type|
    
    describe "#{module_type} time sheet" do 
      
      before_all do
        @module = module_type
      end

      it "should render list of time sheet" do 
        time_sheet = create_time_sheet
        get :index, params: { :module => module_type.pluralize, :module_id => send(module_type).display_id }
        response.should render_template "itil/time_sheets/index"
        response.body.should =~ /#{@agent.name}/
      end

      it "should render list of time sheet in json" do 
        time_sheet = create_time_sheet
        get :index, params: { "#{module_type}_id".to_sym => send(module_type).display_id }, :format => "json"
        response.body.should =~ /#{time_sheet.id}/
      end

      it "should render list of time sheet in nmobile" do 
        time_sheet = create_time_sheet
        get :index, params: { :module => module_type.pluralize, :module_id => send(module_type).display_id }, :format => "nmobile"
        expect(response).to be_successful
        response.body.should =~ /#{@agent.name}/
      end


      it "should render all the time sheet when module is nil" do 
        time_sheet = create_time_sheet
        allow(send(module_type)).to receive(:nil?).and_return(true)
        get :index, params: { :module => module_type.pluralize, 
                    "#{module_type}_id".to_sym => send(module_type).display_id,
                    :agent_id => @agent.id, 
                    :email => @agent.email,
                    :billable => 1,
                    :page => 1,
                    :module_name => module_type }, format: :json
        response.body.should =~ /#{time_sheet.id}/
      end

      it "should raise ActiveRecord exception" do 
        time_sheet = create_time_sheet
        allow(send(module_type)).to receive(:nil?).and_return(true)
        get :index, params: { :module => module_type.pluralize,
                    "#{module_type}_id".to_sym => send(module_type).display_id + 20,
                    :agent_id => @agent.id,
                    :email => "andrea@freshservice.com",
                    :billable => 1,
                    :page => 1,
                    :module_name => module_type }, format: :json
        response.body.should_not =~ /#{time_sheet.id}/
      end

      it "should render the add-time form" do
        time_sheet = create_time_sheet
        get :new, :format => :js, params: { :module_id=> send(module_type).display_id,:module => module_type.pluralize }
        response.should render_template "itil/time_sheets/new"
      end

      it "should render the add-time form" do
        time_sheet = create_time_sheet
        get :new, :format => :nmobile, params: { :module_id=> send(module_type).display_id,:module => module_type.pluralize }
        expect(response).to be_successful
      end

      it "should create a new timer" do
        now = (Time.now.to_f*1000).to_i
        post :create, params: { :time_entry => {   :workable_id => send(module_type).id,
                                         :user_id => @agent.id,
                                         :hhmm => "1:30",
                                         :billable => "1",
                                         :executed_at => DateTime.now.strftime("%d %b, %Y"),
                                         :timer_running => 1,
                                         :note => "#{now}"},
                        :_ => "",
                        :module_id => send(module_type).display_id,
                        :module => module_type.pluralize }
        @account.time_sheets.find_by(note: now).should_not be nil
      end

      it "should render error on failure" do
        now = (Time.now.to_f*1000).to_i
        allow_any_instance_of(Itil::TimeSheet).to receive(:save).and_return(false)
        post :create, params: { :time_entry => {   :workable_id => send(module_type).id,
                                         :user_id => @agent.id,
                                         :hhmm => "1:30",
                                         :billable => "1",
                                         :executed_at => DateTime.now.strftime("%d %b, %Y"),
                                         :timer_running => 1,
                                         :note => "#{now}_not"},
                        :_ => "",
                        :"#{module_type}_id".to_sym => send(module_type).display_id,
                        :module => module_type.pluralize }, :format => "json"
        @account.time_sheets.find_by(note: "#{now}_#{module_type}_not").should be nil
      end

      it "should render the edit timesheet form" do
        time_sheet = create_time_sheet
        get :edit, :format => :js, params: { :id => time_sheet.id, :module_id => send(module_type).display_id, :module => module_type.pluralize }
        response.should render_template "itil/time_sheets/edit"
      end

      it "should render the edit timesheet form for nmobile" do
        time_sheet = create_time_sheet
        get :edit, :format => :nmobile, params: { :id => time_sheet.id, :module_id => send(module_type).display_id, :module => module_type.pluralize }
        expect(response).to be_successful
        expect(response.content_type).to eq("application/json; charset=utf-8")
      end

      it "should edit a timer" do
        now = (Time.now.to_f*1000).to_i
        time_sheet = create_time_sheet("#{now}")
        @account.time_sheets.find_by(note: now).should be_an_instance_of(Itil::TimeSheet)
        put :update,  params: { :time_entry => {   :user_id => @agent.id,
                                         :hhmm => "2:30",
                                         :billable => "1",
                                         :executed_at => DateTime.now.strftime("%d %b, %Y"),
                                         :note => "#{now+1}"},
                        :_ => "",
                        :id => time_sheet.id,
                        :module => module_type.pluralize,
                        "#{module_type}_id".to_sym => send(module_type).display_id, 
                        :module_id => send(module_type).display_id }, :format => "json"
        @account.time_sheets.find_by(note: now + 1).should be_an_instance_of(Itil::TimeSheet)
      end

      it "should render error on update" do
        skip if module_type == 'ticket'
        now = (Time.now.to_f*1000).to_i
        time_sheet = create_time_sheet("#{now}")
        allow_any_instance_of(Itil::TimeSheet).to receive(:update).and_return(false)
        put :update,  params: { :time_entry => {   :user_id => @agent.id,
                                         :hhmm => "2:30",
                                         :billable => "1",
                                         :executed_at => DateTime.now.strftime("%d %b, %Y"),
                                         :note => "#{now+1}"},
                        :_ => "",
                        :id => time_sheet.id,
                        :module => module_type.pluralize,
                        "#{module_type}_id".to_sym => send(module_type).display_id, 
                        :module_id => send(module_type).display_id }, :format => "json"
        @account.time_sheets.find_by(note: now + 1).should be nil
      end

      it "should start a timer" do
        time_sheet = create_time_sheet("Start Timer")
        put :toggle_timer, params: { :id => time_sheet.id, :module => module_type.pluralize, :module_id => send(module_type).display_id }
        send(module_type).time_sheets.first.timer_running.should be_truthy
      end

      it "should stop a timer" do
        time_sheet = create_time_sheet("Stop Timer",true)
        put :toggle_timer, params: { :id => time_sheet.id, :module => module_type.pluralize, :module_id => send(module_type).display_id }
        send(module_type).time_sheets.first.timer_running.should be_falsey
      end

      it "should delete a time sheet entry" do
        time_sheet = create_time_sheet("Note for delete")
        delete :destroy, params: { :id => time_sheet.id,:module => module_type.pluralize, :module_id => send(module_type).display_id }
        send(module_type).time_sheets.first.should be_nil
      end

      it "should render list of time sheet in json when item is nil" do 
        time_sheet = create_time_sheet
        allow_any_instance_of(Itil::TimeSheetsController).to receive(:load_module).and_return(nil)
        allow_any_instance_of(Itil::TimeSheetsController).to receive(:verify_module_permission).and_return(true)
        allow(Itil::TimeSheet).to receive(:user).and_return(time_sheet.user)
        get :index,:format => 'json', params: { "#{module_type}_id".to_s=> send(module_type).display_id, 
                    :agent_id => @agent.id,
                    :email => @agent.email,
                    :billable => 1,
                    :page => 1,
                    :module_name => module_type }
        response.body.should =~ /#{@agent.name}/
      end

      it "should not render list of time sheet in json when requester is not present" do 
        time_sheet = create_time_sheet
        allow_any_instance_of(Itil::TimeSheetsController).to receive(:load_module).and_return(nil)
        allow_any_instance_of(Itil::TimeSheetsController).to receive(:verify_module_permission).and_return(true)
        get :index,:format => 'json', params: { "#{module_type}_id".to_s=> send(module_type).display_id, 
                    :agent_id => @agent.id,
                    :email => Faker::Internet.email,
                    :billable => 1,
                    :page => 1,
                    :module_name => module_type }
        response.body.should =~ /Record Not Found/
      end

      def create_time_sheet (note = "", timer = false)
        time_sheet = FactoryBot.build(:itil_time_sheet, user_id: @agent.id,
                                                    workable_id: send(@module).id,
                                                    account_id: @account.id,
                                                    billable: 1,
                                                    timer_running: timer,
                                                    workable_type: send(@module).class.name,
                                                    note: note)
        time_sheet.save
        time_sheet.reload
      end
    end

  end

  describe "Business Agent" do
    before(:each) do
      allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
    end

    it 'should not access problem, change, and release' do
      skip('ESM: cleanup')
      @module = 'problem'
      create_time_sheet
      get :index, module: module_type.pluralize, module_id: send(module_type).display_id
      response.should render_template "itil/time_sheets/index"
      response.body.should =~ /#{@agent.name}/
    end

    it 'should access ticket timesheet' do
      skip('ESM: cleanup')
      @module = 'ticket'
      create_time_sheet
      get :index, module: module_type.pluralize, module_id: send(module_type).display_id
      response.should render_template "itil/time_sheets/index"
      response.body.should =~ /#{@agent.name}/
    end
  end
end
