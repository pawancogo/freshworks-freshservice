require 'spec_helper'

RSpec.describe Helpdesk::ScenarioAutomationsController do
  include GroupHelper
  include AutomationsHelper

  setup :activate_authlogic

  before_all do
    @group1=create_group(@account, {:name => "Scenario"})
    @group2=create_group(@account, {:name => "Automation"})
    @test_scn=create_scn_automation_rule({ :account_id => @account.id,
                                          :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
                                          }})
    @group_scn=create_scn_automation_rule({ :account_id => @account.id,
                                          :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],:group_ids=>[@group1.id]
                                          }})
    @personal_scn_test=create_scn_automation_rule({ :account_id => @account.id,
                                          :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],:user_ids=>[@agent.id]
                                          }})
  end

  before(:each) do
    @primary_workspace = Workspace.primary_workspace.make_current
    allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return(false)
    @account.reload.make_current
    ci_role = @account.roles.find_by(name: 'Account Admin')&.id
    accessible_workspace = @primary_workspace
    ws_info = {
      workspace_info: [
        { workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: ci_role }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
  end

  it "should go to the index page" do
    get 'index'
    response.should render_template "helpdesk/scenario_automations/index"
    response.body.should =~ /Scenario Automations/
  end

  it "should go to new scenario" do
    allow_any_instance_of(Account).to receive(:urgency_impact_present?).and_return(true)
    get 'new'
    response.should render_template "helpdesk/scenario_automations/new"
    response.body.should =~ /New Scenario/
  end

  it "should go to new scenario with planning fields and wlm enabled" do
    allow_any_instance_of(Account).to receive(:urgency_impact_present?).and_return(true)
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
    planned_fields = [{ label: 'Planned Start Date', name: 'planned_start_date', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date], default: true, field_options: { required_for_create: false, required_for_closure: false } },
                      { label: 'Planned End Date', name: 'planned_end_date', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date], default: true, field_options: { required_for_create: false, required_for_closure: false } },
                      { label: 'Planned Effort', name: 'planned_effort', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, field_options: { required_for_create: false, required_for_closure: false } }]
    %w[Ticket Problem Change Release].each do |mod|
      it_task_form = Account.current.service_forms.find_by(name: "#{mod} Task Form")
      next if it_task_form.blank?
      planned_fields.each do |field|
        it_task_form.create_field(field)
      end
    end
    get 'new'
    response.should render_template "helpdesk/scenario_automations/new"
    response.body.should =~ /New Scenario/
    %w[Ticket Problem Change Release].each do |mod|
      it_task_form = Account.current.service_forms.find_by(name: "#{mod} Task Form")
      next if it_task_form.blank?
      %w[planned_start_date planned_end_date planned_effort].each do |field_name|
        field = it_task_form.find_field_by(:name, field_name)
        next if field.blank?
        it_task_form.delete_field(field.id)
      end
    end
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
  end

  it "should create a new scenario" do
    scn_name = "created by #{Faker::Name.name}"
    post :create, params: {:va_rule =>{"name"=>scn_name, "description"=>Faker::Lorem.sentence(word_count: 3),:accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}},
                   :action_data => [{:name=> "ticket_type", :value=> "Question"}].to_json,
                   :name =>"ticket_type",
                   value: "Question", workspace_id: @primary_workspace.display_id}
    scn = @account.scn_automations.find_by(name: scn_name)
    scn.should_not be_nil
    scn.accessible.should_not be_nil
  end

  it "should create a new scenario" do
    scn_name = "created by #{Faker::Name.name}"
    post :create, params: {va_rule: {name: scn_name, description: Faker::Lorem.sentence(word_count: 3), accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}},
                   action_data: [{name: 'ticket_type', value: 'Question'}].to_json,
                   name: 'ticket_type',
                   value: 'Question', workspace_id: @primary_workspace.display_id}
    assert_response(302)
  end

  it "should create a new scenario" do
    scn_name = "created by #{Faker::Name.name}"
    post :create, params: {va_rule: {name: scn_name, description: Faker::Lorem.sentence(word_count: 3), accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}},
                   name: 'ticket_type',
                   value: 'Question', workspace_id: @primary_workspace.display_id}
    assert_response(200)
  end

  it "should not create a new scenario when invalid placeholder in action_data" do
    user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
    ContactField.find_by(name: 'description').update(user_field_group_id: user_field_group1.id)
    scn_name = "created by #{Faker::Name.name}"
    post :create, params: {va_rule: {name: scn_name, description: Faker::Lorem.sentence(word_count: 3), accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}},
                   action_data: [{name: 'send_email_to_requester', email_subject: '{{ticket.requester.name}}{{ticket.requester.description}}', email_body: '<p>{{ticket.requester.name}}{{ticket.requester.description}}<br></p> '}].to_json,
                   name: 'ticket_type',
                   value: 'Question', workspace_id: @primary_workspace.display_id}
    scn = @account.scn_automations.find_by(name: scn_name)
    scn.should be_nil
  end

  it "should edit selected scenario" do
    get :edit, params: { id: @test_scn.id, workspace_id: @primary_workspace.display_id }
    response.should render_template "helpdesk/scenario_automations/edit"
  end

  it "should clone a selected scenario" do
    get :clone, params: { id: @test_scn.id, workspace_id: @primary_workspace.display_id }
    response.should render_template "helpdesk/scenario_automations/clone"
    assigns(:va_rule).action_data.should be_eql(@test_scn.action_data)
    assigns(:va_rule).filter_data.should be_eql(@test_scn.filter_data)
    assigns(:va_rule).accessible.access_type.should be_eql(@test_scn.accessible.access_type)
  end

  it "should update a scenario" do
    put :update, params: {:va_rule=>{"name"=>"move to Support", "description"=>Faker::Lorem.sentence(word_count: 3),
                           :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}},
                  action_data: [{name: "priority", value: "3"}, {name: "status", value: "3"}].to_json, workspace_id: @primary_workspace.display_id, name: "status", value: "3", id: @test_scn.id}
    @account.scn_automations.find_by(id: @test_scn.id).action_data.should_not be_eql(@test_scn.action_data)
  end

  it "should delete a scenario" do
    delete_scn=create_scn_automation_rule({:account_id=>@account.id,:accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
    delete :destroy, params: {id: delete_scn.id, workspace_id: @primary_workspace.display_id}
    @account.scn_automations.find_by(id: delete_scn.id).should be_nil
  end

  # create personal scenario
  it "should create personal scenario" do
    scn_name = "created by #{Faker::Name.name}"
    post :create, params: {:va_rule =>{"name"=>scn_name, "description"=>Faker::Lorem.sentence(word_count: 3),:accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],:user_ids=>[@agent.id]}},
                   :action_data => [{:name=> "ticket_type", :value=> "Question"}].to_json,
                   name: "ticket_type", workspace_id: @primary_workspace.display_id,
                   value: "Question"}
    scn = @account.reload.scn_automations.find_by(name: scn_name)
    scn.should_not be_nil
    scn.accessible.users.should_not be_nil
  end

  #shared scenarios validation
  it "should not create shared scenrio with existed name" do
    post :create, params: {:va_rule =>{"name"=>@group_scn.name, "description"=>Faker::Lorem.sentence(word_count: 3),
                   :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
                   }},
                   :action_data => [{:name=> "ticket_type", :value=> "Question"}].to_json,
                   name: "ticket_type", workspace_id: @primary_workspace.display_id,
                   value: "Question"}
    scn = @account.scn_automations.find_by(name: @group_scn.name)
    scn.id.should be_eql @group_scn.id
    scn.accessible.access_type.should_not be_eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
  end

  # personal scenario validation
  it "should create shared scenrio with existed name" do
    post :create, params: {:va_rule =>{"name"=>@personal_scn_test.name, "description"=>Faker::Lorem.sentence(word_count: 3),
                   :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
                  }},
                   :action_data => [{:name=> "ticket_type", :value=> "Question"}].to_json,
                   name: "ticket_type", workspace_id: @primary_workspace.display_id,
                   value: "Question"}
    scn = @account.scn_automations.find_by(name: @personal_scn_test.name)
    scn.should_not be_nil
    scn.accessible.should_not be_nil
    scn.accessible.users.should_not be_nil
  end

  # multiple group access

  it "should multiple group access for scenario" do
    scn_name = "created by #{Faker::Name.name}"
    post :create, params: {:va_rule =>{"name"=>scn_name, "description"=>Faker::Lorem.sentence(word_count: 3),
                   :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],
                   :group_ids=>[@group1.id,@group2.id]}},
                   :action_data => [{:name=> "ticket_type", :value=> "Question"}].to_json,
                   :name =>"ticket_type",
                   :value=>"Question"}
    scn = @account.reload.scn_automations.find_by(name: scn_name)
    scn.should_not be_nil
    scn.accessible.groups.should_not be_nil
    scn.accessible.groups.map{|group| group.id}.should eql [@group1.id,@group2.id]
  end

  # all to groups
  it "should add group access to scenario" do
    put :update, params: {:va_rule=>{"name"=>@test_scn.name, "description"=>Faker::Lorem.sentence(word_count: 3),
                           :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],:group_ids=>[@group1.id]}},
                  :action_data=>[{:name=>"priority", :value=>"3"},{:name=>"status", :value=>"3"}].to_json,  :name=>"status", :value=>"3",:id=>@test_scn.id}
    scn = @account.scn_automations.find_by(id: @test_scn.id)
    scn.action_data.should_not be_eql(@test_scn.action_data)
    scn.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
    scn.accessible.groups.map{|group| group.id}.should eql [@group1.id]
  end

  # only_me to groups

   # groups to only_me
  it "should update user access to scenario" do
    put :update, params: {:va_rule=>{"name"=>@group_scn.name, "description"=>Faker::Lorem.sentence(word_count: 3),
                           :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]}},
                  :action_data=>[{:name=>"priority", :value=>"3"},{:name=>"status", :value=>"3"}].to_json,  :name=>"status", :value=>"3",:id=>@group_scn.id}
    scn = @account.reload.scn_automations.find_by(id: @group_scn.id)
    scn.accessible.access_type.should eql Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
    scn.accessible.groups.should be_empty
  end

  # scenario action - backslash as value
  it 'should update action item category value with backslash' do
    old_action_data = @test_scn.action_data
    put :update, params: { va_rule: { name: 'Test backslash', description: Faker::Lorem.sentence(word_count: 3),
                           accessible_attributes: {access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}},
                  action_data: [{name: 'set_nested_fields', category_name: 'category', value: 'black\\slash', nested_rules: "[{ \"name\" : \"sub_category\", \"value\" : \"abc\\d\" }, { \"name\" : \"item_category\", \"value\" : \"bb\\\\bb\" }]"}].to_json, name: 'status', value: '3', id: @test_scn.id }
    @account.scn_automations.find_by(id: @test_scn.id).action_data.should_not be_eql(old_action_data)
  end
end
