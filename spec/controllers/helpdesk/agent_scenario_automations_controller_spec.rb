require 'spec_helper'

describe Helpdesk::ScenarioAutomationsController do
  include TicketHelper
  include RolesHelper
  include AutomationsHelper
  include Ticket::TicketFieldsSpecHelper
  include WorkspaceHelper
  include Helpdesk::AccessibleElements

  setup :activate_authlogic

  before_all do
  	@now = (Time.now.to_f*1000).to_i
  	@test_role = create_role({:name => "Second: New role test #{@now}",
                              :privilege_list => ["manage_tickets", "edit_ticket_properties", "view_solutions", "manage_solutions",
                                                  "view_forums", "0", "0", "0", "0",
                                                  "", "0", "0", "0", "0"]} )
    @new_agent = add_test_agent(@account,{:role => @test_role.id})
    @new_agent.make_current
    @test_scn=create_scn_automation_rule({ :account_id => @account.id,
                                          :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],:user_ids=>[@new_agent.id]
                                          }})
  end

  before(:each) do
    log_in(@new_agent)
  end

  it "should go to the index page" do
    get 'index'
    response.should render_template "helpdesk/scenario_automations/index"
    response.body.should =~ /Scenario Automations/
  end

  it "should go to new scenario" do
    get 'new'
    response.should render_template "helpdesk/scenario_automations/new"
    response.body.should =~ /New Scenario/
  end

  it "should create a new personal scenario with other accesses" do
    allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
    scn_name = "created by #{Faker::Name.name}"
    post :create, params: {:va_rule =>{"name"=>scn_name, "description"=>Faker::Lorem.sentence(word_count: 3),:accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]}},
                   :action_data => [{:name=> "ticket_type", :value=> "Question"}].to_json,
                   :name =>"ticket_type",
                   :value=>"Question"}
    scn = @account.scn_automations.find_by(name: scn_name)
    scn.should_not be_nil
    scn.accessible.access_type.should be_eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
  end

  it "should edit selected scenario" do
    get :edit, params: { :id =>@test_scn.id }
    response.should render_template "helpdesk/scenario_automations/edit"
  end

  it "should update a scenario" do
    put :update, params: {:va_rule=>{"name"=>"move to Support", "description"=>Faker::Lorem.sentence(word_count: 3),
                           :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]}},
                  :action_data=>[{:name=>"priority", :value=>"3"},{:name=>"status", :value=>"3"}].to_json,  :name=>"status", :value=>"3",:id=>@test_scn.id}
    scn = @account.scn_automations.find_by(id: @test_scn.id)
    scn.action_data.should_not be_eql(@test_scn.action_data)
    scn.accessible.access_type.should be_eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
  end

  it "should not update a scenario" do
    put :update, params: {:va_rule=>{"name"=>"", "description"=>Faker::Lorem.sentence(word_count: 3),
                           :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]}},
                  :action_data=>[{:name=>"priority", :value=>TicketConstants::PRIORITY_KEYS_BY_NAME["high"]},{:name=>"status", :value=> ::Ticket::TicketField::TicketStatus::PENDING }].to_json,  :name=>"status", :value=> ::Ticket::TicketField::TicketStatus::PENDING,:id=>@test_scn.id}
    expect(response).to be_successful
  end

  it "should clone a selected scenario" do
    clone_scn=create_scn_automation_rule({:account_id=>@account.id,:accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],:user_ids=>[@new_agent.id]}})
    get :clone, params: { :id => clone_scn.id }
    response.should render_template "helpdesk/scenario_automations/clone"
    assigns(:va_rule).action_data.should be_eql(clone_scn.action_data)
    assigns(:va_rule).filter_data.should be_eql(clone_scn.filter_data)
    assigns(:va_rule).accessible.access_type.should be_eql(clone_scn.accessible.access_type)
  end

  it "should delete a scenario" do
    delete_scn=create_scn_automation_rule({:account_id=>@account.id,:accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],:user_ids=>[@new_agent.id]}})
    delete :destroy, params: {:id=>delete_scn.id}
    @account.scn_automations.find_by(id: delete_scn.id).should be_nil
  end

  it "should create a new scenario" do
  	scn_name="Scenrio test"
    post :create, params: {:va_rule =>{"name"=>scn_name, "description"=>Faker::Lorem.sentence(word_count: 3),
                   :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
                  }},
                   :action_data => [{:name=> "ticket_type", :value=> "Question"}].to_json,
                   :name =>"ticket_type",
                   :value=>"Question"}
    scn = @account.scn_automations.find_by(name: scn_name)
    scn.should_not be_nil
    scn.accessible.should_not be_nil
    scn.accessible.users.should_not be_nil
  end

  context 'task custom fields' do
    include FormFieldTestHelper

    def create_custom_fields
     [:bigint, :date, :decimal, :boolean].each { |type| create_custom_field(type) }
     create_custom_field(:string, { column_name: 'cf_blob01' })
     create_custom_field(:text, { column_name: 'cf_blob02' })
    end

    def task_form_setup
     Account.current.ticket_task_form.destroy if Account.current.ticket_task_form
     ticket_task_form = Account.current.build_ticket_task_form(name: 'Ticket Task Form'.freeze, fields: FormService::ItTaskFields.get_default_fields)
     ticket_task_form.save!
    end

    def form
     Account.current.ticket_task_form
    end

    def field_class
     Itil::ItTaskFormField
    end

    before_all do
     Account.current.reload
     task_form_setup
     create_custom_fields
     @cust_scn = create_scn_automation_rule({ account_id: @account.id, accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users], user_ids: [@new_agent.id] },
                  action_data: [{ name: "add_task", add_task3: "Scenario automations ", note: "", group_belongs: "", assign_to: "0", notify_before: "0", due_in: "1800",
                     custom_field: { cf_custom_text: "custom text", cf_custom_paragraph: "", cf_custom_number: "", cf_custom_dropbox: "0", cf_custom_date: "2022-01-11 00:00:00", cf_custom_date_time: "2022-01-25 00:30:00"}, identity: "add_task3" }]})
    end

    it 'should create a new scenario with task custom fields' do
      allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
      scn_name = 'Scenrio test'
      post :create, params: { va_rule: { name: scn_name, description: Faker::Lorem.sentence(word_count: 3),
             accessible_attributes: { access_type: 0 }},
             action_data: [{ 'name': 'add_task', 'add_task3': {'add_task3': 'Scenario automations', 'note': '', 'group_belongs': '', 'assign_to': '0', 'notify_before': '0', 'due_in': '1800',
              'cf_custom_text': 'custom text', 'cf_custom_paragraph': '', 'cf_custom_number': '', 'cf_custom_dropbox': '0', 'cf_custom_date_date': '11-01-2022',
               'cf_custom_date_time_date': ["25-01-2022", "12:30am"]}, 'identity': "add_task3"}].to_json }
      scn = @account.scn_automations.find_by(name: scn_name)
      scn.should_not be_nil
      scn.accessible.should_not be_nil
      scn.accessible.users.should_not be_nil
    end

    it 'should edit task custom fields' do
      get :edit, params: { id: @cust_scn.id }
      response.should render_template "helpdesk/scenario_automations/edit"
    end

    it 'should update' do
      put :update, params: { id: @cust_scn.id, va_rule: { name: 'TEST', description: Faker::Lorem.sentence(word_count: 3),
             accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users] }},
             action_data: [{ 'name': 'add_task', 'add_task3': {'add_task3': 'Scenario automations', 'note': '', 'group_belongs': '', 'assign_to': '0', 'notify_before': '0', 'due_in': '1800',
              'cf_custom_text': 'updated text', 'cf_custom_paragraph': 'paragraph', 'cf_custom_number': '10', 'cf_custom_dropbox': '0', 'cf_custom_date_date': '11-01-2022',
               'cf_custom_date_time_date': ["25-01-2022", "12:30am"]}, 'identity': "add_task3"}].to_json }
      @cust_scn.reload
      @cust_scn.name.should be_eql('TEST')
      @cust_scn.action_data[0][:custom_field][:cf_custom_text].should be_eql('updated text')
    end
  end

  context 'Non Filterable Ticket Fields' do

    before_all do
      @test_scenario = create_scn_automation_rule({ account_id: @account.id,
                                        accessible_attributes: { access_type:Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
                                        }})
      @account.ticket_fields.reload.all_custom_fields.destroy_all
      @account.clear_ticket_fields_from_cache
      @text_field = create_custom_text_field(field_type: 'text', old_limit: false)
      @para_field = create_custom_text_field(field_type: 'paragraph', old_limit: false)
    end

    after(:all) do
      @account.clear_ticket_fields_from_cache
    end

    it 'should create a new scenario with text fields' do
      allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
      scn_name = 'Scenrio test'
      post :create, params: { va_rule: { name: scn_name, description: Faker::Lorem.sentence(word_count: 3),
                      accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] }},
                      action_data: [{ name: @text_field.name, field_type: 'custom_text', value: 'custom text field' }].to_json,
                      name: @text_field.name,
                      field_type: 'custom_text',
                      value: 'custom text field'
                    }
      scn = @account.scn_automations.find_by(name: scn_name)
      scn.should_not be_nil
      scn.accessible.should_not be_nil
    end

    it 'should create a new scenario with para fields' do
      allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
      scn_name = 'Scenrio test'
      post :create, params: { va_rule: { name: scn_name, description: Faker::Lorem.sentence(word_count: 3),
                      accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] }},
                      action_data: [{ name: @para_field.name, field_type: 'custom_paragraph', value: 'custom para field' }].to_json,
                      name: @text_field.name,
                      field_type: 'custom_paragraph',
                      value: 'custom para field'
                    }
      scn = @account.scn_automations.find_by(name: scn_name)
      scn.should_not be_nil
      scn.accessible.should_not be_nil
    end

    it "should go to new scenario" do
      create_dropdown_field
      create_ticket_nested_field
      get 'new'
      response.should render_template "helpdesk/scenario_automations/new"
      response.body.should =~ /New Scenario/
    end

    it 'should update scenario' do
      put :update, params: { va_rule: { name: 'TEST', description: Faker::Lorem.sentence(word_count: 3),
                      accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] }},
                      action_data: [{ name: @text_field.name, field_type: 'custom_text', value: 'updated scenario' }].to_json,
                      name: @text_field.name,
                      field_type: 'custom_text',
                      value: 'updated scenario',
                      id: @test_scenario.id
                      }
      @test_scenario.reload
      @test_scenario.should_not be_nil
      @test_scenario.accessible.should_not be_nil
    end
  end
  describe 'ESM cases' do
    before_all do
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @test_object = Object.new.extend(AutomationControllerMethods)
    end

    it "should go to the index page" do
      get 'index'
      response.should render_template "helpdesk/scenario_automations/index"
      response.body.should =~ /Scenario Automations/
    end

    it "should go to new scenario" do
      get 'new'
      response.should render_template "helpdesk/scenario_automations/new"
      response.body.should =~ /New Scenario/
    end

    it "should edit selected scenario" do
      get :edit, params: { id: @test_scn.id }
      response.should render_template "helpdesk/scenario_automations/edit"
    end

    it "should list workspace scenarios" do
      accessible_scenarios(@primary_ws.display_id)
    end
  end
end
