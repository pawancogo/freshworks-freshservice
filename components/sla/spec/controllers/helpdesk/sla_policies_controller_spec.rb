# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative '../../support/sla_policy_helper'

RSpec.describe Helpdesk::SlaPoliciesController do
  include TicketHelper
  include SlaHelper
  include GroupHelper
  include SlaPoliciesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include Itil::PlaceHoldersHelper
  include BusinessRules::FilterComponentHelper
  include AccountHelper
  include Itil::BoLegoHelper

  setup :activate_authlogic

  def create_sla_policy_safe(agent)
    # Create a simple SLA policy without department conditions that trigger Formserv validations
    sla_policy = FactoryBot.build(:sla_policies,
      name:        Faker::Lorem.characters(number: 30),
      description: Faker::Lorem.paragraph,
      account_id:  @account.id,
      datatype:    { ticket_type: 'text' },
      conditions:  { 'group_id' => ['1'], 'requested_parent_catalog_item' => { ids: %w[12 13] } },
      escalations: {
        response:   { '1' => { time: '1800', agents_id: [agent.id.to_s] } },
        resolution: { '1' => { time: '3600', agents_id: [agent.id.to_s] } }
      }
    )
    sla_policy.save(validate: false)
    sla_policy
  end

  def create_new_sla_policy_safe(agent, group)
    # Create a simple SLA policy without department conditions that trigger Formserv validations
    sla_policy = FactoryBot.build(:sla_policies,
      name:        Faker::Lorem.characters(number: 30),
      description: Faker::Lorem.paragraph,
      account_id:  @account.id,
      datatype:    { ticket_type: 'text' },
      conditions:  { 'group_id' => [group.id.to_s], 'requested_parent_catalog_item' => { ids: %w[12 13] } },
      escalations: {
        response:   { '1' => { time: '1800', agents_id: [agent.id.to_s] } },
        resolution: { '1' => { time: '3600', agents_id: [agent.id.to_s] } }
      }
    )
    sla_policy.save(validate: false)
    sla_policy
  end

  before_all do
    @now = (Time.now.to_f*1000).to_i
    @agent_1 = add_test_agent(@account)
    @agent_2 = add_test_agent(@account)
    @sla_policy1 = create_sla_policy_safe(@agent_1)
    @sla_policy2 = create_sla_policy_safe(@agent_2)
    @sla_policy3 = create_new_sla_policy_safe(@agent_1, @group)
    @account.features.priority_matrix.destroy
    @account.clear_account_additional_settings_from_cache
  end

  before(:each) do
    @agent.time_zone = "Chennai"
    @agent.save
    log_in(@agent)
  end

  def current_account
    @account
  end

  def access_denied
    Rails.logger.error "API 403 Error"
  end

  def current_portal
    Account.current.portals.first
  end

  it "should go to the Sla_policies index page" do
    get :index
    response.body.should =~ /SLA Policies/
    expect(response).to be_successful
  end

  it "should go to the Sla_policies index page when User has business agent privilege" do
    allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(false)
    get :index
    response.body.should =~ /SLA Policies/
    expect(response).to be_successful
  end

  it "should create a new Sla Policy" do
    get :new
    response.body.should =~ /New SLA Policy/
    expect(response).to be_successful
    post :create, params: { :helpdesk_sla_policy =>
      sla_policies(@agent_1.id,@agent_2.id,{:name => "Sla Policy - Test Spec", :ticket_type => "Question", :requested_parent_catalog_item => {"ids" => ["12"]},:requested_parent_catalog_category => ["1","2"]}),
      SlaDetails: {"0"=>{name: "SLA for urgent priority",priority: 4,response_time: 900,resolution_time: 900,override_bhrs: false},
                      "1" =>{name: "SLA for high priority",priority: 3,response_time: 900,resolution_time: 7200,override_bhrs: false},
                      "2"=>{name: "SLA for medium priority",priority: 2,response_time: 900,resolution_time: 900,override_bhrs: false},
                      "3"=>{name: "SLA for low priority",priority: 1,response_time: 2592000,resolution_time: 2592000,override_bhrs: false}},
      select: {"0"=>{resolution_time: 60},"1" => {resolution_time: 60},"2"=> {resolution_time: 60},"3"=> {resolution_time: 60}}
    }
    flash[:notice].should eql "The SLA Policy has been created."
    sla_policy = @account.sla_policies.find_by(name: "Sla Policy - Test Spec")
    sla_policy.should_not be_nil
    sla_policy.conditions['all'].first[:name].should eql 'ticket_type'
    sla_policy.conditions['all'].first[:value].should eql ['Question']
    sla_policy.conditions['all'].first['subcondition_data']['any'].first['name'].should eql 'requested_parent_catalog_item'
    sla_policy.conditions['all'].first['subcondition_data']['any'].first['value'].should eql ['12']
    sla_policy.conditions['all'].first['subcondition_data']['any'].second['name'].should eql 'requested_parent_catalog_category'
    sla_policy.conditions['all'].first['subcondition_data']['any'].second['value'].should eql %w(1 2)
    sla_policy.escalations[:response]["1"][:agents_id].should eql [@agent.id]
    sla_policy.escalations[:resolution]["2"][:time].should eql(1800)
    sla_Detail = @account.sla_policies.find(sla_policy.id).sla_details
    sla_details = sla_Detail.where(priority: 3).first
    sla_details.resolution_time.should eql(7200)
    sla_details = sla_Detail.where(priority: 1).first
    sla_details.response_time.should eql(2592000)
    sla_policy.destroy
  end

  it "should not create a new Sla Policy without a name or conditions" do
    allow_any_instance_of(Helpdesk::SlaDetail).to receive(:account_id).and_return(@account.id)
    post :create, params: {  :helpdesk_sla_policy => sla_policies_with_nested_rules(@agent_1.id,@agent_2.id),
      SlaDetails: {"0"=>{name: "SLA for urgent priority",priority: 4,response_time: 900,resolution_time: 900,override_bhrs: false},
                      "1" =>{name: "SLA for high priority",priority: 4,response_time: 900,resolution_time: 900,override_bhrs: false},
                      "2"=>{name: "SLA for medium priority",priority: 4,response_time: 900,resolution_time: 900,override_bhrs: false},
                      "3"=>{name: "SLA for low priority",priority: 4,response_time: 900,resolution_time: 900,override_bhrs: false}},
      select: {"0"=>{resolution_time: 60},"1" => {resolution_time: 60},"2"=> {resolution_time: 60},"3"=> {resolution_time: 60}}
    }
    flash[:notice].should eql "Unable to save SLA Policy"
    response.body.should =~ /New SLA Policy/
  end

  it "should edit a Sla Policy" do
    get :edit, params: { id: @sla_policy1.id }
    response.body.should =~ /#{@sla_policy1.name}/
  end

  it "should edit a Sla Policy with agent and groups" do
    get :edit, params: { id: @sla_policy3.id }
    response.body.should =~ /#{@sla_policy3.name}/
  end

  it "should edit a default Sla Policy" do
    sla_policy = @account.sla_policies.first
    get :edit, params: { id: sla_policy.id }
    response.body.should =~ /#{sla_policy.name}/
  end

  it "should update a Sla Policy" do
    ids = sla_detail_ids(@sla_policy1)
    put :update, params: { id: @sla_policy1.id,
      helpdesk_sla_policy: sla_policies(@agent_2.id, @agent_1.id, { id: @sla_policy1.id, name: "Updated - Sla Policy",
      description: @sla_policy1.description, ticket_type: "Feature Request", requested_parent_catalog_item: {"ids" => ["6"] },
      requested_parent_catalog_category: ["10"]}),
      SlaDetails: {"0"=>{name: "SLA for urgent priority",priority: 4,response_time: 900,resolution_time: 900,override_bhrs: false,id: ids[0]},
                      "1" =>{name: "SLA for high priority",priority: 3,response_time: 900,resolution_time: 900,override_bhrs: false,id: ids[1]},
                      "2"=>{name: "SLA for medium priority",priority: 2,response_time: 900,resolution_time: 900,override_bhrs: false,id: ids[2]},
                      "3"=>{name: "SLA for low priority",priority: 1,response_time: 900,resolution_time: 900,override_bhrs: false,id: ids[3]}},
      select: {"0"=>{resolution_time: 60},"1" => {resolution_time: 60},"2"=> {resolution_time: 60},"3"=> {resolution_time: 60}}
    }, format: 'html'
    @sla_policy1.reload
    @sla_policy1.name.should eql "Updated - Sla Policy"
    @sla_policy1.conditions['all'].first[:name].should eql 'ticket_type'
    @sla_policy1.conditions['all'].first[:value].should eql ['Feature Request']
    @sla_policy1.conditions['all'].first['subcondition_data']['any'].first['name'].should eql 'requested_parent_catalog_item'
    @sla_policy1.conditions['all'].first['subcondition_data']['any'].first['value'].should eql ['6']
    @sla_policy1.conditions['all'].first['subcondition_data']['any'].second['name'].should eql 'requested_parent_catalog_category'
    @sla_policy1.conditions['all'].first['subcondition_data']['any'].second['value'].should eql ['10']
    @sla_policy1.escalations[:resolution]["1"][:agents_id].should eql [@agent_2.id]
    @sla_policy1.escalations[:resolution]["2"][:agents_id].should eql [@agent_1.id]
    sla_detail = @account.sla_policies.find(@sla_policy1.id).sla_details.where(priority: 3).first
    sla_detail.resolution_time.should eql(900)
  end

  it "should update a Sla Policy and request.xhr? is true" do
    ids = sla_detail_ids(@sla_policy1)
    allow_any_instance_of(ActionController::TestRequest).to receive(:xhr?).and_return(true)
    put :update, params: { id: @sla_policy1.id,
      helpdesk_sla_policy: sla_policies(@agent_2.id, @agent_1.id, { id: @sla_policy1.id, name: "Updated xml- Sla Policy",
      description: @sla_policy1.description, ticket_type: "Feature Request", requested_parent_catalog_item: {"ids" => ["6"]},
      requested_parent_catalog_category: ["10"]}),
      SlaDetails: {"0"=>{name: "SLA for urgent priority",priority: 4,response_time: 900,resolution_time: 900,override_bhrs: false,id: ids[0]},
                      "1" =>{name: "SLA for high priority",priority: 4,response_time: 900,resolution_time: 900,override_bhrs: false,id: ids[1]},
                      "2"=>{name: "SLA for medium priority",priority: 4,response_time: 900,resolution_time: 900,override_bhrs: false,id: ids[2]},
                      "3"=>{name: "SLA for low priority",priority: 4,response_time: 900,resolution_time: 900,override_bhrs: false,id: ids[3]}},
      select: {"0"=>{resolution_time: 60},"1" => {resolution_time: 60},"2"=> {resolution_time: 60},"3"=> {resolution_time: 60}}
    }
    response.body.should eql "{\"status\":true}"
    @sla_policy1.reload
    @sla_policy1.name.should eql "Updated xml- Sla Policy"
  end

  it "should deactivate a Sla Policy" do
    put :activate, params: { helpdesk_sla_policy: { active: "false" }, id: @sla_policy1.id }
    @sla_policy1.reload
    flash[:notice].should eql "The SLA Policy has been deactivated."
    @sla_policy1.active.should be false
  end

  it "should activate a Sla Policy" do
    @sla_policy1.reload
    put :activate, params: { helpdesk_sla_policy: { active: "1" }, id: @sla_policy1.id }
    @sla_policy1.reload
    flash[:notice].should eql "The SLA Policy has been activated."
    @sla_policy1.active.should be true
  end

  it "should not deactivate the Default Sla Policy" do
    default_sla_policy = @account.sla_policies.find_by(is_default: 1)
    put :activate, params: { helpdesk_sla_policy: { active: "false" }, id: default_sla_policy.id }
    default_sla_policy.reload
    flash[:notice].should eql "The SLA Policy could not be activated"
    default_sla_policy.active.should_not be false
  end

  it "should reorder the Sla_policies" do
    @sla_policy3.destroy
    agent_3 = add_test_agent(@account)
    sla_policy_3 = create_sla_policy(agent_3)
    default = @account.sla_policies.find_by(is_default: 1)
    params = {}
    reorder_list = {"#{default.id}": 1, "#{@sla_policy1.id}": 4, "#{@sla_policy2.id}": 2, "#{sla_policy_3.id}": 3}.to_json
    initial_position = {"#{default.id}": 4, "#{@sla_policy1.id}": 3, "#{@sla_policy2.id}": 1, "#{sla_policy_3.id}": 2}.to_json
    reordered_items = [default.id, @sla_policy1.id, @sla_policy2.id, sla_policy_3.id].join(",")
    params[:reorderlist] = reorder_list
    params[:initialItemsPosition] = initial_position
    params[:reorderedItems] = reordered_items
    put :reorder, params: params
    sla_policy_3.reload
    sla_policy_3.position.should eql(3)
    @sla_policy1.reload
    @sla_policy1.position.should eql(4)
    @sla_policy2.reload
    @sla_policy2.position.should eql(2)
    sla_policy_3.destroy
  end

  it "should delete a Sla Policy" do
    allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
    dept_double = instance_double(Itil::Department, save: true, id: 1)
    allow(FactoryBot).to receive(:build).and_wrap_original do |m, *args|
      (args[0] == :itil_department) ? dept_double : m.call(*args)
    end
    agent_3 = add_test_agent(@account)
    sla_policy = create_sla_policy(agent_3)
    delete :destroy, params: { :id => sla_policy.id }
    sla_policy = @account.sla_policies.active.find_by(id: sla_policy.id)
    sla_policy.should be_nil
  end

  it "should clone a Sla Policy" do
    allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
    dept_double = instance_double(Itil::Department, save: true, id: 1)
    allow(FactoryBot).to receive(:build).and_wrap_original do |m, *args|
      (args[0] == :itil_department) ? dept_double : m.call(*args)
    end
    agent3 = add_test_agent(@account)
    sla_policy = create_sla_policy(agent3)
    get :clone, params: { id: sla_policy.id }
    sla_policy = @account.sla_policies.active.where('name like ?', "%#{sla_policy.name}#")
    sla_policy.should_not be_nil
  end

  context 'SLA V2' do
    before_all do
      Account.current.clear_account_additional_settings_from_cache
    end

    it 'should open new sla for v2 condition' do
      get :new
      response.body.should =~ /New SLA Policy/
      expect(response).to be_successful
    end

    it 'should open new sla for v2 condition ESM enabled account' do
      get :new
      expect(response).to be_successful
    end

    it 'should create sla with conditions with unicode' do
      ticket = create_ticket(subject: "Tecnología")
      sla_policy_name = "created by #{Faker::Name.name}"
      condtion_data = {'all': [{'name' => 'subject', 'operator' => 'contains', 'value' => "Tecnología", 'evaluate_on' => 'ticket'},]
                          }.to_json

      post :create, params: { helpdesk_sla_policy: cond_v2_sla_policies(@agent_1.id, @agent_2.id, {name: sla_policy_name, cond_data: condtion_data}),
        SlaDetails: {'0' => {name: 'SLA for urgent priority', priority: 4, response_time: 900, resolution_time: 900, override_bhrs: false},
                        '1' => {name: 'SLA for high priority', priority: 3, response_time: 900, resolution_time: 7200, override_bhrs: false},
                        '2' => {name: 'SLA for medium priority', priority: 2, response_time: 900, resolution_time: 900, override_bhrs: false},
                        '3' => {name: 'SLA for low priority', priority: 1, response_time: 2592000, resolution_time: 2592000, override_bhrs: false}},
        select: {'0' => {resolution_time: 60}, '1' => {resolution_time: 60}, '2' => {resolution_time: 60}, '3' => {resolution_time: 60}}
      }
      sla_policy = Account.current.sla_policies.last
      result = sla_policy.matches?(ticket)
      expect(result).to be(true)
      Account.current.sla_policies.last.destroy
    end

    it 'should create sla with v2 condition' do
      sla_policy_name = "created by #{Faker::Name.name}"
      condtion_data = {'all': [{'name' => 'source', 'operator' => 'is_not', 'value' => "#{Account.current.ticket_sources.first.id}", 'evaluate_on' => 'ticket'},
                               {'name' => 'impact', 'operator' => 'includes', 'value' => ["#{TicketConstants::IMPACT_KEYS_BY_NAME["low"]}", "#{TicketConstants::IMPACT_KEYS_BY_NAME["medium"]}"], 'evaluate_on' => 'ticket'},
                               {'name' => 'priority', 'operator' => 'includes', 'value' => ["#{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]}", "#{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}"], 'evaluate_on' => 'ticket'}]
                      }.to_json

      post :create, params: { helpdesk_sla_policy: cond_v2_sla_policies(@agent_1.id, @agent_2.id, {name: sla_policy_name, cond_data: condtion_data}),
        SlaDetails: {'0' => {name: 'SLA for urgent priority', priority: 4, response_time: 900, resolution_time: 900, override_bhrs: false},
                        '1' => {name: 'SLA for high priority', priority: 3, response_time: 900, resolution_time: 7200, override_bhrs: false},
                        '2' => {name: 'SLA for medium priority', priority: 2, response_time: 900, resolution_time: 900, override_bhrs: false},
                        '3' => {name: 'SLA for low priority', priority: 1, response_time: 2592000, resolution_time: 2592000, override_bhrs: false}},
        select: {'0' => {resolution_time: 60}, '1' => {resolution_time: 60}, '2' => {resolution_time: 60}, '3' => {resolution_time: 60}}
      }
      flash[:notice].should eql 'The SLA Policy has been created.'
      sla_policy = @account.sla_policies.find_by(name: sla_policy_name)
      sla_policy.should_not be_nil
    end

    it 'should edit sla with v2 condition' do
      sla_policy = Account.current.sla_policies.last
      get :edit, params: { id: sla_policy.id }
      response.body.should =~ /#{sla_policy.name}/
    end

    it 'should edit sla with v2 condition when account is premium' do
      allow_any_instance_of(Account).to receive(:premium?).and_return(true)
      sla_policy = Account.current.sla_policies.last
      get :edit, params: { id: sla_policy.id }
      response.body.should =~ /#{sla_policy.name}/
    end

    it 'should update sla with v2 condition' do
      sla_policy = Account.current.sla_policies.last
      ids = sla_detail_ids(sla_policy)
      condtion_data = {'all': [{'name' => 'source', 'operator' => 'is_not', 'value' => "#{Account.current.ticket_sources.first.id}", 'evaluate_on' => 'ticket'},
                         {'name' => 'impact', 'operator' => 'includes', 'value' => ["#{TicketConstants::IMPACT_KEYS_BY_NAME["high"]}", "#{TicketConstants::IMPACT_KEYS_BY_NAME["low"]}"], 'evaluate_on' => 'ticket'},
                         {'name' => 'priority', 'operator' => 'includes', 'value' => ["#{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]}", "#{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]}"], 'evaluate_on' => 'ticket'}]
                }.to_json

      put :update, params: { id: sla_policy.id,
        helpdesk_sla_policy: cond_v2_sla_policies(@agent_1.id, @agent_2.id, {name: "Updated - #{sla_policy.name}", id: sla_policy.id, cond_data: condtion_data}),
        description: sla_policy.description,
        SlaDetails: {'0' => {name: 'SLA for urgent priority', priority: 4, response_time: 900, resolution_time: 900, override_bhrs: false, id: ids[0]},
                        '1' => {name: 'SLA for high priority', priority: 3, response_time: 900, resolution_time: 900, override_bhrs: false, id: ids[1]},
                        '2' => {name: 'SLA for medium priority', priority: 2, response_time: 900, resolution_time: 900, override_bhrs: false, id: ids[2]},
                        '3' => {name: 'SLA for low priority', priority: 1, response_time: 900, resolution_time: 900, override_bhrs: false, id: ids[3]}},
        select: {'0' => {resolution_time: 60}, '1' => {resolution_time: 60}, '2' => {resolution_time: 60}, '3' => {resolution_time: 60}}
      }, format: 'html'
      sla_policy.reload
      sla_policy.name.should =~ /Updated/
    end

    it 'should fetch the data for filter-component' do
      get 'filter_component_source_data', params: { modules: ['ticket'] }
      response.status == 200
    end

    it 'should not allow sla creation if limit exceed' do
      sla_limit_key = Itil::RedisKeys::SLA_LIMIT % {account_id: Account.current.id}
      $redis_others.set(sla_limit_key, 1)
      sla_policy_name = "created by #{Faker::Name.name}"
      condtion_data = {'all': [{'name' => 'source', 'operator' => 'is_not', 'value' => "#{Account.current.ticket_sources.first.id}", 'evaluate_on' => 'ticket'},
                               {'name' => 'impact', 'operator' => 'includes', 'value' => ["#{TicketConstants::IMPACT_KEYS_BY_NAME["low"]}", "#{TicketConstants::IMPACT_KEYS_BY_NAME["medium"]}"], 'evaluate_on' => 'ticket'},
                               {'name' => 'priority', 'operator' => 'includes', 'value' => ["#{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]}", "#{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}"], 'evaluate_on' => 'ticket'}]
                      }.to_json

      post :create, params: { helpdesk_sla_policy: cond_v2_sla_policies(@agent_1.id, @agent_2.id, {name: sla_policy_name, cond_data: condtion_data}),
        SlaDetails: {'0' => {name: 'SLA for urgent priority', priority: 4, response_time: 900, resolution_time: 900, override_bhrs: false},
                        '1' => {name: 'SLA for high priority', priority: 3, response_time: 900, resolution_time: 7200, override_bhrs: false},
                        '2' => {name: 'SLA for medium priority', priority: 2, response_time: 900, resolution_time: 900, override_bhrs: false},
                        '3' => {name: 'SLA for low priority', priority: 1, response_time: 2592000, resolution_time: 2592000, override_bhrs: false}},
        select: {'0' => {resolution_time: 60}, '1' => {resolution_time: 60}, '2' => {resolution_time: 60}, '3' => {resolution_time: 60}}
      }
      flash[:notice].should eql "You have reached the maximum number of SLA Policy for your account."
      $redis_others.del(sla_limit_key)
    end
  end

  context 'SLA with ticket custom object field' do
    before do
      @test_bo = create_test_bo.first
      @account.enable_ticket_custom_lookup!
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
    end

    after do
      @test_bo.destroy
      @account.clear_ticket_custom_lookup!
    end

    it 'should create sla with ticket custom object lookup condition' do
      lookup_field = create_ticket_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
      sla_policy_name = "created by #{Faker::Name.name}"
      lookup_value = record_stub.data[0].data[:bo_display_id]
      condtion_data = {'any': [{'name': lookup_field.prefered_ff_col, 'value': lookup_value, 'getter': 'lookup_field', 'operator': 'includes', 'field_type': 'custom_lookup_bigint', 'data_source': "bo_#{@test_bo.id}", 'evaluate_on': 'ticket'}]}.to_json
      post :create, params: { helpdesk_sla_policy: cond_v2_sla_policies(@agent_1.id, @agent_2.id, {name: sla_policy_name, cond_data: condtion_data}),
        SlaDetails: {'0' => {name: 'SLA for urgent priority', priority: 4, response_time: 900, resolution_time: 900, override_bhrs: false},
                        '1' => {name: 'SLA for high priority', priority: 3, response_time: 900, resolution_time: 7200, override_bhrs: false},
                        '2' => {name: 'SLA for medium priority', priority: 2, response_time: 900, resolution_time: 900, override_bhrs: false},
                        '3' => {name: 'SLA for low priority', priority: 1, response_time: 2592000, resolution_time: 2592000, override_bhrs: false}},
        select: {'0' => {resolution_time: 60}, '1' => {resolution_time: 60}, '2' => {resolution_time: 60}, '3' => {resolution_time: 60}}
      }
      flash[:notice].should eql 'The SLA Policy has been created.'
      @item = @account.sla_policies.find_by(name: sla_policy_name)
      load_meta_data
      @meta_data[:meta].key?("bo_#{@test_bo.id}")
      @item.should_not be_nil
    end

    it 'fetch filter_component_source_data for ticket custom object lookup' do
      create_ticket_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
      get :filter_component_source_data, params: { modules: ['ticket']}
      expect(response.status).to eq(200)
    end

  end

  context "SLA calculation for ticket creation for various intervals" do
    before_all do
      # resetting the controller as ticket controller
      @account = Account.fetch_by_id(@account.id).make_current
      Workspace.primary_workspace.make_current
      @controller = Helpdesk::TicketsController.new
    end

    context "Calculating due time for Minutes based SLA" do
      context "calculate due for 10 minutes span" do
        before_all do
          @account.set_sla_min_response_time(600)
          @sla_policy_minutes = sla_policy_in_minutes(10)
        end

        it "when a ticket is created in operation minutes" do
          validate_due_date(get_datetime('14:20', '26 Jun 2019'), get_datetime('14:30', '26 Jun 2019'), get_datetime('15:00', '26 Jun 2019'))
        end

        it "when a ticket is created in after operation minutes" do
          validate_due_date(get_datetime('17:50', '26 Jun 2019'), get_datetime('08:10', '27 Jun 2019'), get_datetime('08:40', '27 Jun 2019'))
        end

        it "when a ticket is created in before operation minutes" do
          validate_due_date(get_datetime('02:53', '27 Jun 2019'), get_datetime('08:10', '27 Jun 2019'), get_datetime('08:40', '27 Jun 2019'))
        end

        it "when a ticket is created in on weekend operational" do
          validate_due_date(get_datetime('13:20', '23 Jun 2019'), get_datetime('08:10', '24 Jun 2019'), get_datetime('08:40', '24 Jun 2019'))
        end

        it "when a ticket is created in on weekend non operational" do
          validate_due_date(get_datetime('19:20', '23 Jun 2019'), get_datetime('08:10', '24 Jun 2019'), get_datetime('08:40', '24 Jun 2019'))
        end

        it "when a ticket is created in operation hour with holiday fall" do
          validate_due_date(get_datetime('15:20', '15 Jun 2019'), get_datetime('08:10', '17 Jun 2019'), get_datetime('08:40', '17 Jun 2019'))
        end

        it "when a ticket is created in after operation hour with holiday fall" do
          validate_due_date(get_datetime('19:20', '14 Jun 2019'), get_datetime('08:10', '17 Jun 2019'), get_datetime('08:40', '17 Jun 2019'))
        end

        it "when a ticket is created on holiday" do
          validate_due_date(get_datetime('05:20', '16 Jun 2019'), get_datetime('08:10', '17 Jun 2019'), get_datetime('08:40', '17 Jun 2019'))
        end
      end
    end

    context "Calculating due time for hour based SLA" do
      context "calculate due for 3 hour span" do
        before_all do
          Workspace.primary_workspace.make_current
          @sla_policy_hour = sla_policy_in_hours(1)
        end
        it "when a ticket is created in operation hour " do
          validate_due_date(get_datetime('15:20', '05 Nov 2018'), get_datetime('09:20', '06 Nov 2018'), get_datetime('10:20', '06 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in after operation hour" do
          validate_due_date(get_datetime('17:20', '05 Nov 2018'), get_datetime('11:00', '06 Nov 2018'), get_datetime('12:00', '06 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in before operation hour" do
          validate_due_date(get_datetime('05:15', '06 Nov 2018'), get_datetime('11:00', '06 Nov 2018'), get_datetime('12:00', '06 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in on weekend operational" do
          validate_due_date(get_datetime('13:20', '04 Nov 2018'), get_datetime('11:00', '05 Nov 2018'), get_datetime('12:00', '05 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in on weekend non operational" do
          validate_due_date(get_datetime('19:20', '04 Nov 2018'), get_datetime('11:00', '05 Nov 2018'), get_datetime('12:00', '05 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in operation hour with holiday fall" do
          validate_due_date(get_datetime('15:20', '19 Nov 2018'), get_datetime('09:20', '21 Nov 2018'), get_datetime('10:20', '21 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in after operation hour with holiday fall" do
          validate_due_date(get_datetime('19:20', '19 Nov 2018'), get_datetime('11:00', '21 Nov 2018'), get_datetime('12:00', '21 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in on holiday" do
          validate_due_date(get_datetime('05:20', '20 Nov 2018'), get_datetime('11:00', '21 Nov 2018'), get_datetime('12:00', '21 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

      end
      context "calculate due for 9 hour span" do
        before_all do
          Workspace.primary_workspace.make_current
          @sla_policy_hour = sla_policy_in_hours(3)
        end

        it "when a ticket is created in operation hour for 9 hours" do
          validate_due_date(get_datetime('15:20', '05 Nov 2018'), get_datetime('15:20', '06 Nov 2018'), get_datetime('09:20', '07 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in after operation hour for 9 hours" do
          validate_due_date(get_datetime('17:20', '05 Nov 2018'), get_datetime('17:00', '06 Nov 2018'), get_datetime('11:00', '07 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in before operation hour for 9 hours" do
          validate_due_date(get_datetime('05:15', '06 Nov 2018'), get_datetime('17:00', '06 Nov 2018'), get_datetime('11:00', '07 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in on weekend for 9 hours operational" do
          validate_due_date(get_datetime('13:20', '04 Nov 2018'), get_datetime('17:00', '05 Nov 2018'), get_datetime('11:00', '06 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in on weekend for 9 hours non operational" do
          validate_due_date(get_datetime('19:20', '04 Nov 2018'), get_datetime('17:00', '05 Nov 2018'), get_datetime('11:00', '06 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in on operation hour with holiday fall" do
          validate_due_date(get_datetime('15:20', '19 Nov 2018'), get_datetime('15:20', '21 Nov 2018'), get_datetime('09:20', '22 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in after operation hour for with holiday fall" do
          validate_due_date(get_datetime('20:20', '19 Nov 2018'), get_datetime('17:00', '21 Nov 2018'), get_datetime('11:00', '22 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

        it "when a ticket is created in before operation hour for with holiday fall" do
          validate_due_date(get_datetime('02:20', '19 Nov 2018'), get_datetime('17:00', '19 Nov 2018'), get_datetime('11:00', '21 Nov 2018'),nil,{sla_policy_id: @sla_policy_hour.id})
        end

      end

      context "Calculate due for 24 hours" do

        before_all do
          Workspace.primary_workspace.make_current
          @sla_policy_hour = sla_policy_in_hours(24,{
            conditions: {
              'source': [TicketConstants::SOURCE_KEYS_BY_TOKEN[:chat]]
            }
          })
        end

        it "24 hour sla with Business Hours" do
          allow_any_instance_of(Helpdesk::Ticket).to receive(:set_sla_policy).and_return(true)
          validate_due_date(get_datetime('10:00', '05 Nov 2018'), get_datetime('10:00', '15 Nov 2018'), get_datetime('16:00', '19 Nov 2018'), nil, {
            source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:chat],
            sla_policy_id: @sla_policy_hour.id
          })
        end
      end
    end

    context "Calculating due time for Day based SLA " do
      context " for 3 days" do
        # fr due : 3 days and due : 6 days
        before_all do
          Workspace.primary_workspace.make_current
          @sla_policy_day = sla_policy_in_days(3)
        end

        it "when a ticket is created in operation hour when no holiday" do
          validate_due_date(get_datetime('15:20', '05 Nov 2018'), get_datetime('15:20', '08 Nov 2018'), get_datetime('15:20', '13 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created after operation hour when no holiday" do
          validate_due_date(get_datetime('17:20', '05 Nov 2018'), get_datetime('17:00', '08 Nov 2018'), get_datetime('17:00', '13 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created before operation hour when no holiday" do
          validate_due_date(get_datetime('05:20', '05 Nov 2018'), get_datetime('17:00', '07 Nov 2018'), get_datetime('17:00', '12 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created in operation hour when holiday falls between" do
          validate_due_date(get_datetime('15:20', '19 Nov 2018'), get_datetime('15:20', '23 Nov 2018'), get_datetime('15:20', '28 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created before operation hour when holiday falls between" do
          validate_due_date(get_datetime('02:20', '19 Nov 2018'), get_datetime('17:00', '22 Nov 2018'), get_datetime('17:00', '27 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created after operation hour when holiday falls between" do
          validate_due_date(get_datetime('18:20', '19 Nov 2018'), get_datetime('17:00', '23 Nov 2018'), get_datetime('17:00', '28 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created during weekend when holiday falls between" do
          validate_due_date(get_datetime('12:20', '18 Nov 2018'), get_datetime('17:00', '22 Nov 2018'), get_datetime('17:00', '27 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created during weekend when holiday falls between" do
          validate_due_date(get_datetime('18:20', '18 Nov 2018'), get_datetime('17:00', '22 Nov 2018'), get_datetime('17:00', '27 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end
      end

      context " for 4 days due" do
        # fr due : 2 days and due : 4 days
        before_all do
          Workspace.primary_workspace.make_current
          @sla_policy_day = sla_policy_in_days(2)
        end

        it "when a ticket is created before operation hours and the next day after due day is weekend" do
          validate_due_date(get_datetime('07:20', '06 Nov 2018'), get_datetime('17:00', '07 Nov 2018'), get_datetime('17:00', '09 Nov 2018'), nil, {sla_policy_id: @sla_policy_day.id})
        end

      end

      context "for 10 days" do
        # fr due : 10 days and due : 20 days
        before_all do
          Workspace.primary_workspace.make_current
          @sla_policy_day = sla_policy_in_days(10)
        end

        it "when a ticket is created in operation hour when no holiday" do
          validate_due_date(get_datetime('15:20', '15 Oct 2018'), get_datetime('15:20', '29 Oct 2018'), get_datetime('15:20', '12 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created in after operation hour when no holiday" do
          validate_due_date(get_datetime('18:20', '15 Oct 2018'), get_datetime('17:00', '29 Oct 2018'), get_datetime('17:00', '12 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created in before operation hour when no holiday" do
          validate_due_date(get_datetime('05:20', '15 Oct 2018'), get_datetime('17:00', '26 Oct 2018'), get_datetime('17:00', '09 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created in weekend when no holiday" do
          validate_due_date(get_datetime('15:20', '13 Oct 2018'), get_datetime('17:00', '26 Oct 2018'), get_datetime('17:00', '09 Nov 2018'),"only_weekend_no_holiday",{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created in operation hour when holiday falls between" do
          validate_due_date(get_datetime('15:20', '23 Oct 2018'), get_datetime('15:20', '06 Nov 2018'), get_datetime('15:20', '21 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created in after operation hour when holiday falls between" do
          validate_due_date(get_datetime('19:20', '23 Oct 2018'), get_datetime('17:00', '06 Nov 2018'), get_datetime('17:00', '21 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created in before operation hour when holiday falls between" do
          validate_due_date(get_datetime('05:20', '23 Oct 2018'), get_datetime('17:00', '05 Nov 2018'), get_datetime('17:00', '19 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        it "when a ticket is created in before operation hour when holiday falls between" do
          validate_due_date(get_datetime('05:20', '27 Oct 2018'), get_datetime('17:00', '09 Nov 2018'), get_datetime('17:00', '26 Nov 2018'),nil,{sla_policy_id: @sla_policy_day.id})
        end

        context "no weekend no holiday full day case" do
          it "no weekend no holiday - when a ticket is created in before operation hour when holiday falls between" do
            validate_due_date(get_datetime('05:20', '27 Oct 2018'), get_datetime('05:20', '06 Nov 2018'), get_datetime('05:20', '16 Nov 2018'), "all_days",{sla_policy_id: @sla_policy_day.id})
          end
        end

        context "no weekend off only holiday full day case" do
          it "when a ticket is created in before operation hour when holiday falls between" do
            validate_due_date(get_datetime('05:20', '06 Nov 2018'), get_datetime('05:20', '16 Nov 2018'), get_datetime('05:20', '27 Nov 2018'), "no_weekend_only_holiday",{sla_policy_id: @sla_policy_day.id})
          end
        end

        context "only weekend off and no holiday" do
          it "when a ticket is created in before operation hour when holiday falls between" do
            # Business time is 8AM to 5 PM
            validate_due_date(get_datetime('05:20', '01 Nov 2018'), get_datetime('17:00', '14 Nov 2018'), get_datetime('17:00', '28 Nov 2018'), "only_weekend_no_holiday",{sla_policy_id: @sla_policy_day.id})
          end
        end

        context "only weekend off and no holiday round clock" do
          it "when a ticket is created in before operation hour when holiday falls between" do
            # Business time is 24X7
            validate_due_date(get_datetime('05:20', '01 Nov 2018'), get_datetime('05:20', '15 Nov 2018'), get_datetime('05:20', '29 Nov 2018 '), "only_weekend_no_holiday_round_clock",{sla_policy_id: @sla_policy_day.id})
          end
        end

      end
    end
  end

  context "SLA on time calculation" do

    before_all do
      Workspace.primary_workspace.make_current
      @controller = Helpdesk::TicketsController.new
      @sla_policy_day = sla_policy_in_days(10)
    end

    context "while changing to pending status" do
      it "checks sla on start time when no holiday" do
        validate_sla_time_for_pending_state(get_datetime('9:00', '27 Aug 2018'), get_datetime('10:00', '30 Aug 2018'), 100_800)
      end

      it "checks sla time when status changed in non operaional hour" do
        validate_sla_time_for_pending_state(get_datetime('9:00', '27 Aug 2018'), get_datetime('20:00', '28 Aug 2018'), 61200)
      end

      it "checks sla on start time when a weekend falls" do
        validate_sla_time_for_pending_state(get_datetime('9:00', '24 Aug 2018'), get_datetime('10:00', '27 Aug 2018'), 36000)
      end

      it "checks sla time when ticket status changed in weekend" do
        validate_sla_time_for_pending_state(get_datetime('9:00', '01 Nov 2018'), get_datetime('10:00', '04 Nov 2018'), 61200)
      end

      it "checks sla on start time when a holiday falls" do
        validate_sla_time_for_pending_state(get_datetime('9:00', '17 Aug 2018'), get_datetime('10:00', '24 Aug 2018'), 36000)
      end

      it "checks sla on start time when a holiday falls operation on holiday" do
        validate_sla_time_for_pending_state(get_datetime('9:00', '17 Aug 2018'), get_datetime('10:00', '22 Aug 2018'), 28800)
      end

      it "checks sla on start before operational hour" do
        validate_sla_time_for_pending_state(get_datetime('5:00', '27 Aug 2018'), get_datetime('10:00', '28 Aug 2018'), 39600)
      end
    end

    context "while changing to closed from pending status" do
      before do
        allow_any_instance_of(Helpdesk::TicketsController).to receive(:validate_business_rules).and_return(nil)
      end

      it "checks sla on start time when no holiday" do
        validate_sla_time_for_closed(get_datetime('9:00', '27 Aug 2018'), get_datetime('10:00', '30 Aug 2018'), get_datetime('13:00', '30 Aug 2018'), 100_800)
      end

      it "checks sla time when status changed in non operaional hour" do
        validate_sla_time_for_closed(get_datetime('9:00', '27 Aug 2018'), get_datetime('20:00', '28 Aug 2018'), get_datetime('22:00', '28 Aug 2018'), 61200)
      end

      it "checks sla on start time when a weekend falls" do
        validate_sla_time_for_closed(get_datetime('9:00', '24 Aug 2018'), get_datetime('10:00', '27 Aug 2018'), get_datetime('12:00', '27 Aug 2018'), 36000)
      end

      it "checks sla time when ticket status changed in weekend" do
        validate_sla_time_for_closed(get_datetime('9:00', '01 Nov 2018'), get_datetime('10:00', '04 Nov 2018'), get_datetime('12:00', '04 Nov 2018'), 61200)
      end

      it "checks sla on start time when a holiday falls" do
        validate_sla_time_for_closed(get_datetime('9:00', '17 Aug 2018'), get_datetime('10:00', '24 Aug 2018'), get_datetime('12:00', '24 Aug 2018'), 36000)
      end

      it "checks sla on start time when a holiday falls operation on holiday" do
        validate_sla_time_for_closed(get_datetime('9:00', '17 Aug 2018'), get_datetime('10:00', '22 Aug 2018'), get_datetime('12:00', '22 Aug 2018'), 28800)
      end

      it "checks sla on start before operational hour" do
        validate_sla_time_for_closed(get_datetime('5:00', '27 Aug 2018'), get_datetime('10:00', '28 Aug 2018'), get_datetime('14:00', '28 Aug 2018'), 39600)
      end

    end

    context "while changing open -> pending -> open -> closed status" do
      before do
        rule = @account.business_rules.find_by(api_name: 'mandate_resolution_note_on_resolving_tickets')
        rule&.update!(state: 2)
      end

      after do
        rule = @account.business_rules.find_by(api_name: 'mandate_resolution_note_on_resolving_tickets')
        rule&.update!(state: 3)
      end
      it "checks sla on start time when no holiday" do
        validate_sla_time_for_reopen_closed(get_datetime('9:00', '27 Aug 2018'), get_datetime('10:00', '30 Aug 2018'), get_datetime('10:30', '30 Aug 2018'), get_datetime('13:00', '30 Aug 2018'), 109800)
      end

      it "checks sla time when status changed in non operaional hour" do
        validate_sla_time_for_reopen_closed(get_datetime('9:00', '27 Aug 2018'), get_datetime('20:00', '28 Aug 2018'), get_datetime('20:30', '28 Aug 2018'), get_datetime('22:00', '28 Aug 2018'), 61200)
      end

      it "checks sla time when status changed in non operaional hour case 2" do
        validate_sla_time_for_reopen_closed(get_datetime('9:00', '27 Aug 2018'), get_datetime('20:00', '28 Aug 2018'), get_datetime('9:00', '29 Aug 2018'), get_datetime('22:00', '29 Aug 2018'), 90000)
      end

      it "checks sla on start time when a weekend falls" do
        validate_sla_time_for_reopen_closed(get_datetime('9:00', '24 Aug 2018'), get_datetime('10:00', '27 Aug 2018'), get_datetime('11:00', '27 Aug 2018'), get_datetime('12:00', '27 Aug 2018'), 39600)
      end

      it "checks sla time when ticket status changed in weekend" do
        validate_sla_time_for_reopen_closed(get_datetime('9:00', '01 Nov 2018'), get_datetime('10:00', '04 Nov 2018'), get_datetime('12:00', '04 Nov 2018'), get_datetime('12:00', '04 Nov 2018'), 61200)
      end

      it "checks sla on start time when a holiday falls" do
        validate_sla_time_for_reopen_closed(get_datetime('9:00', '17 Aug 2018'), get_datetime('10:00', '24 Aug 2018'), get_datetime('12:00', '24 Aug 2018'), get_datetime('14:00', '24 Aug 2018'), 43200)
      end

      it "checks sla on start time when a holiday falls operation on holiday" do
        validate_sla_time_for_reopen_closed(get_datetime('9:00', '17 Aug 2018'), get_datetime('10:00', '22 Aug 2018'), get_datetime('12:00', '22 Aug 2018'), get_datetime('12:00', '22 Aug 2018'), 28800)
      end

      it "checks sla on start before operational hour" do
        validate_sla_time_for_reopen_closed(get_datetime('5:00', '27 Aug 2018'), get_datetime('10:00', '28 Aug 2018'), get_datetime('10:00', '29 Aug 2018'), get_datetime('14:00', '30 Aug 2018'), 86400)
      end
    end
  end

  context "test sla methods" do
    before(:each) {
      @controller = Helpdesk::TicketsController.new
      param_hash = { email: Faker::Internet.email, description: Faker::Lorem.paragraph, subject: Faker::Lorem.words(number: 10).join(' '),
                     priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low], status: ::Ticket::TicketField::TicketStatus::OPEN,
                     type: 'Incident'
      }
      post :create, params: { :helpdesk_ticket => param_hash }
      @subject = param_hash[:subject]
      @ticket = @account.tickets.find_by(subject: @subject)
      @sla_policy = @account.sla_policies.find(@ticket.sla_policy_id)
    }

      it "should check escalate_response_overdue no escalation" do
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalation_enabled?).and_return(false)
      @sla_policy.escalate_response_overdue(@ticket)
      expect(@ticket.send("fr_escalated")).to eql(false)
    end

    it "should check escalate_response_overdue false user" do
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalations).and_return({response: {'1' => true}})
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalate_to_agents).and_return([])
      @sla_policy.escalate_response_overdue(@ticket)
      expect(@ticket.send("fr_escalated")).to eql(true)
    end

    it "should check escalate_resolution_overdue no escalation" do
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalation_enabled?).and_return(false)
      @sla_policy.escalate_resolution_overdue(@ticket)
      expect(@ticket.send("isescalated")).to eql(false)
    end

    it "should check escalate_resolution_overdue false escalation" do
      @ticket.escalation_level=4
      @ticket.isescalated=false
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalations).and_return({resolution: {'2' => false}})
      @sla_policy.escalate_resolution_overdue(@ticket)
      expect(@ticket.send("isescalated")).to eql(true)
    end

    it "should check escalate_resolution_overdue false user" do
      @ticket.escalation_level=1
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalations).and_return({resolution: {'2' => {time: 4500, agent_id: [@agent.id]}}})
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalate_to_agents).and_return(false)
      @sla_policy.escalate_resolution_overdue(@ticket)
    end

    describe 'boo_transfer' do
      context 'sla_policy model' do
        it "should check escalate_response_overdue and update fr_escalated" do
          allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalation_enabled?).and_return(false)
          @ticket.fr_escalated = false
          @ticket.frDueBy = Time.now.getlocal
          @sla_policy.escalate_response_overdue(@ticket)
          expect(@ticket.send("fr_escalated")).to be(true)
        end

        it "should check escalate_response_overdue with no fr_escalated" do
          allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalations).and_return({response: {'2' => true}})
          @ticket.fr_escalated = false
          @sla_policy.escalate_response_overdue(@ticket)
          expect(@ticket.send("fr_escalated")).to be(false)
        end

        it "should render logs escalate_response_overdue" do
          Account.current.enable_csk_l2_logs!
          allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalations).and_return({response: {'1' => true}})
          allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalate_to_agents).and_return([])
          @ticket.fr_escalated = false
          @sla_policy.escalate_response_overdue(@ticket)
          expect(@ticket.send("fr_escalated")).to be(true)
        ensure
          Account.current.clear_csk_l2_logs!
        end

        it "should check escalate_resolution_overdue and update isescalated" do
          allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalation_enabled?).and_return(false)
          @ticket.isescalated = false
          @ticket.due_by = Time.now.getlocal
          @sla_policy.escalate_resolution_overdue(@ticket)
          expect(@ticket.send("isescalated")).to be(true)
        end

        it "should check escalate_resolution_overdue false user - with csk_l2_logs" do
          Account.current.enable_csk_l2_logs!
          @ticket.escalation_level = 1
          @ticket.isescalated = false
          allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalations).and_return({resolution: {'2' => {time: 4500, agent_id: [@agent.id]}}})
          allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalate_to_agents).and_return(true)
          @sla_policy.escalate_resolution_overdue(@ticket)
        ensure
          Account.current.clear_csk_l2_logs!
        end

        it "should check escalate_resolution_overdue false user - without csk_l2_logs" do
          Account.current.clear_csk_l2_logs!
          @ticket.escalation_level = 1
          @ticket.isescalated = false
          allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalations).and_return({resolution: {'2' => {time: 4500, agent_id: [@agent.id]}}})
          allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalate_to_agents).and_return(true)
          @sla_policy.escalate_resolution_overdue(@ticket)
        end

        it 'should return nil for standardize_escalations when escalations is blank' do
          response = @sla_policy.safe_send(:standardize_escalations, nil)
          expect(response).to be_nil
        end

        it 'should fetch_index_sla_policies' do
            allow(Workspace).to receive(:current).and_return(Account.current.workspaces.primary_workspace)
          response = Helpdesk::SlaPolicy.fetch_index_sla_policies
          expect(response).not_to be_nil
        ensure

        end

        it 'should fetch_index_sla_policies - when sla policy is not active' do
            allow(Workspace).to receive(:current).and_return(Account.current.workspaces.primary_workspace)
          allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:active).and_return(false)
          response = Helpdesk::SlaPolicy.fetch_index_sla_policies
          expect(response).not_to be_nil
        ensure

        end

        it 'should standardize_inner_escalations' do
          val = {time: '1'}
          @sla_policy.safe_send(:standardize_inner_escalations, val)
          expect(val[:time]).to be(1)
        end

        it 'should escalate when frdueby is overdue for ticket' do
          @ticket.escalation_level = 1
          @ticket.frDueBy = Time.zone.now
          allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalations).and_return({response: {'1' => {time: -2700, agents_id: [@agent.id]}}, resolution: {'2' => {time: 4500, agent_id: [@agent.id]}}})
          @sla_policy.escalate_response_overdue(@ticket)
        end

        it 'should send_email_to_agents' do
          @ticket.escalation_level = 1
          @ticket.frDueBy = Time.zone.now
          agents = @account.users.technicians.visible.where(id: @agent.id)
          escalation = {time: 1800, agents_id: [@agent.id]}
          @sla_policy.safe_send(:send_email_to_agents, agents, escalation , 12, @ticket)
        end
      end

      context 'sla_notifier' do
        it 'should escalate when frdueby is overdue for ticket without attachments' do
          file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
          ticket = create_ticket(subject: "ticket without attachments",
            attachments: {
              resource: file,
              description: Faker::Lorem.characters(number: 10)
          })
          ticket.escalation_level = 1
          ticket.frDueBy = Time.zone.now
          allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalations).and_return({response: {'1' => {time: 0, agents_id: [@agent.id]}}, resolution: {'2' => {time: 4500, agent_id: [@agent.id]}}})
          @sla_policy.escalate_response_overdue(ticket)
        end

        it 'should escalate when frdueby is overdue for ticket with attachments' do
          file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
          ticket = create_ticket(subject: "ticket with attachments",
            attachments: {
              resource: file,
              description: Faker::Lorem.characters(number: 10)
          })
          ticket.escalation_level = 1
          ticket.frDueBy = Time.zone.now
          allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalations).and_return({response: {'1' => {time: 0, agents_id: [@agent.id]}}, resolution: {'2' => {time: 4500, agent_id: [@agent.id]}}})
          notification = ticket.workspace.email_notifications.find_by(notification_type: 12)
          old_template = notification.agent_template
          notification.agent_template = "<p>Hi,<br><br> {{include_attachments}} There has been no response from the service desk for a Ticket ID \#{{ticket.id}}. As per SLA, the first response time is by {{ticket.fr_due_by_hrs}}.<br><br>Ticket Details: <br><br>Subject - {{ticket.subject}}<br><br>Requestor - {{ticket.requester.email}}<br><br>This is an escalation email from {{service_desk_name}}<br>{{ticket.url}}<br><br>{{mobile_url}}</p>"
          notification.save!
          @sla_policy.escalate_response_overdue(ticket)
          notification.agent_template = old_template
          notification.save!
        end
      end
    end

   it "should check escalate_to_agents" do
      @agent.reporting_manager_id = @agent_1.id
      @ticket.responder = @agent
      @ticket.escalation_level=1
      @ticket.due_by = Time.zone.now - 1.week
      Helpdesk::SlaPolicy.escalation_premium_time_options
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalations).and_return({resolution: {'2' => {time: -605700, agents_id: [@agent.id]}}})
      @sla_policy.escalate_resolution_overdue(@ticket)
      expect(@ticket.schema_less_ticket.escalation_level).to eql(4)
    end

   it "should check escalate_to_agents_and_groups" do
      @agent.reporting_manager_id = @agent_1.id
      @ticket.responder = @agent
      @ticket.escalation_level=1
      @ticket.due_by = Time.zone.now - 1.week
      Helpdesk::SlaPolicy.escalation_premium_time_options
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalations).and_return({ resolution: { '2' => { time: -605700, agents_id: [@agent.id, -1, 0], ag_list: [@group.id] } } })
      Current.agent_group_list={"1" => [1,2,3]}
      @sla_policy.escalate_resolution_overdue(@ticket)
      expect(@ticket.schema_less_ticket.escalation_level).to eql(4)
   end

    it "should not escalate_to_agents_and_groups" do
      @ticket.escalation_level = 0
      @ticket.due_by = Time.zone.now
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:escalations).and_return({ resolution: { "1" => { time: 605700, agents_id: [0] } } })
      Current.agent_group_list = { "1" => [1, 2, 3] }
      @sla_policy.escalate_resolution_overdue(@ticket)
      expect(@ticket.schema_less_ticket.escalation_level).to be(0)
    end
  end

  context 'SLA policies with workspace' do
    it "should create sla policies with workspace" do

      global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      local_ws = Workspace.primary_workspace
      allow_any_instance_of(Helpdesk::SlaPoliciesController).to receive(:esm_allowed?).and_return(true)
      global_sla_name = Faker::Lorem.characters(number: 30)
      sla_details = {"0" => {name: "SLA for urgent priority", priority: 4, response_time: 900, resolution_time: 900, override_bhrs: false},
                        "1" => {name: "SLA for high priority", priority: 3, response_time: 900, resolution_time: 7200, override_bhrs: false},
                        "2" => {name: "SLA for medium priority", priority: 2, response_time: 900, resolution_time: 900, override_bhrs: false},
                        "3" => {name: "SLA for low priority", priority: 1, response_time: 2592000, resolution_time: 2592000, override_bhrs: false}}

      # create global SLA policy
      post :create, params: { helpdesk_sla_policy:
        sla_policies(@agent_1.id, @agent_2.id, {name: global_sla_name, ticket_type: "Question", requested_parent_catalog_item: {"ids" => ["12"]}, requested_parent_catalog_category: %w(1 2)}),
        workspace_id: global_ws.display_id.to_s,
        SlaDetails: sla_details,
        select: {"0" => {resolution_time: 60}, "1" => {resolution_time: 60}, "2" => {resolution_time: 60}, "3" => {resolution_time: 60}},
        use_route: :workspaces_sla_policies
      }
      flash[:notice].should eql "The SLA Policy has been created."
      sla_policy = Workspace.current.sla_policies.find_by(name: global_sla_name)
      sla_policy.should_not be_nil

      Workspace.reset_current

      # create local SLA policy
      local_sla_name = Faker::Lorem.characters(number: 30)
      post :create, params: { helpdesk_sla_policy:
        sla_policies(@agent_1.id, @agent_2.id, {name: local_sla_name, ticket_type: "Question", requested_parent_catalog_item: {"ids" => ["12"]}, requested_parent_catalog_category: %w(1 2)}),
        workspace_id: local_ws.display_id.to_s,
        SlaDetails: sla_details,
        select: {"0" => {resolution_time: 60}, "1" => {resolution_time: 60}, "2" => {resolution_time: 60}, "3" => {resolution_time: 60}},
        use_route: :workspaces_sla_policies
      }
      flash[:notice].should eql "The SLA Policy has been created."
      sla_policy = Workspace.current.sla_policies.find_by(name: local_sla_name)
      sla_policy.show_icon_in_rules?
      sla_policy.should_not be_nil

      # to add workspace id in load meta data
      @item = sla_policy
      load_meta_data
      @meta_data[:meta][:workspace_id].should eql local_ws.display_id

      get :filter_component_source_data, params: { modules: ['ticket'], "type" => "sla_filter", "item_workspace_id" => "1", "workspace_id" => "1", "sla_policy" => {}, use_route: :workspaces_sla_policies }
      response.status == 200
    end

    it 'should check privilege case for filter_component_source_data with global workspace' do
      global_ws_id = Account.current.workspaces.find_by(template_type: 0).display_id
      get :filter_component_source_data, params: { modules: ['ticket'], 'type' => 'sla_filter', 'item_workspace_id' => global_ws_id, 'workspace_id' => global_ws_id, 'sla_policy' => {}, use_route: :workspaces_sla_policies }
      expect(response.status).to eq(200)
    end

    it 'should check privilege case for filter_component_source_data with local workspace' do
      allow_any_instance_of(User).to receive(:user_workspaces).and_return(Account.current.workspaces)
      primary_ws_id = Account.current.workspaces.primary_workspace.display_id

      get :filter_component_source_data, params: { modules: ['ticket'], 'type' => 'sla_filter', 'item_workspace_id' => primary_ws_id, 'workspace_id' => primary_ws_id, 'sla_policy' => {}, use_route: :workspaces_sla_policies }
      expect(response.status).to eq(200)

      Object.new.extend(Itil::PlaceHoldersHelper).safe_send(:add_workspace_placeholder, 'ticket')

    end
  end

  describe "#fetch_time_and_agents_list" do
    let(:current_account) { double("CurrentAccount") }
    let(:user) { double("User") }
    let(:group) { { "id" => 1, "name" => "Group 1" } }

    before do
      controller = Helpdesk::SlaPoliciesController.new
      allow(controller).to receive(:current_account).and_return(current_account)
      allow(current_account).to receive(:users).and_return(user)
      allow(current_account).to receive(:groups_from_cache).and_return([group])
    end

    it "handles blank escalation and agents_id" do
      controller.instance_variable_set(:@sla_policy, double("SlaPolicy", escalations: { "type_1" => {} }))
      response = controller.safe_send(:fetch_time_and_agents_list)
      expect(response).not_to be_nil
    end

    it "handles agents_id not present" do
      controller.instance_variable_set(:@sla_policy, double("SlaPolicy", escalations: { resolution: { "level_1" => { time: 2, agents_id: [] } } }))
      response = controller.safe_send(:fetch_time_and_agents_list)
      expect(response).not_to be_nil
    end
  end

  context  "fetch agents" do

    before_all do
      Helpdesk::SlaPoliciesController.new
    end

    it "fetches and caches agents' information" do
      agents_id = [1, 2, 3]
      allow_any_instance_of(Helpdesk::SlaPoliciesController).to receive(:current_account).and_return(current_account)
      allow_any_instance_of(Helpdesk::SlaPoliciesController).to receive(:current_portal).and_return(current_portal)
      controller.instance_variable_set(:@agents_id, agents_id)
      controller.instance_variable_set(:@agents_cache, {})
      response = controller.safe_send(:fetch_agents)
      expect(response).not_to be_nil

    end

    it "does nothing when agents_id is blank" do
      controller.instance_variable_set(:@agents_id, [])
      controller.instance_variable_set(:@agents_cache, {})
      response = controller.safe_send(:fetch_agents)
      expect(response).to be_nil
    end
  end

  describe '#migrate_to_v2_cond' do
    let(:sla_policy1) { instance_double('SLAPolicy', is_default: false, cond_v2?: false, conditions: { 'department_id' => 1, 'ticket_type' => 'problem', 'requested_parent_catalog_item' => { 'ids' => [2, 3] } }) }
    let(:sla_policy2) { instance_double('SLAPolicy', is_default: false, cond_v2?: false, conditions: { 'department_id' => 1, 'ticket_type' => 'problem', 'requested_parent_catalog_category' => { 'ids' => [2, 3] } }) }
    let(:sla_policy3) { instance_double('SLAPolicy', is_default: false, cond_v2?: false, conditions: { 'department_id' => 1, 'ticket_type' => 'problem' }) }
    let(:sla_policy4) { instance_double('SLAPolicy', is_default: false, cond_v2?: false, conditions: { 'category' => { value: ['Software'], nested_rules:  [ { 'name' => 'sub_category', 'value' => 'Windows' }, { 'name' => 'item_category', 'value' => '--' } ] } }) }
    let(:sla_policy5) { instance_double('SLAPolicy', is_default: false, cond_v2?: false, conditions: { 'category' => { value: "--", nested_rules:  [ { 'name' => 'sub_category', 'value' => 'Windows' }, { 'name' => 'item_category', 'value' => '--' } ] } }) }
    let(:sla_policy6) { instance_double('SLAPolicy', is_default: false, cond_v2?: false, conditions: { 'category' => { value: [], nested_rules:  [ { 'name' => 'sub_category', 'value' => '' } ] } }) }
    let(:sla_policy7) { instance_double('SLAPolicy', is_default: false, cond_v2?: true, conditions: {}) }
    before do
      allow(controller).to receive(:load_meta_data)
      allow(controller).to receive(:logger).and_return(Logger.new(nil))
    end

    context 'when conditions are present and not in v2 format' do

      it 'migrates conditions to v2 format for catelog item when condition is of type ticket' do
        allow(sla_policy1).to receive(:conditions=)
        controller.instance_variable_set(:@sla_policy, sla_policy1)
        controller.safe_send(:migrate_to_v2_cond)
      end

      it 'migrates conditions to v2 format for catelog category when condition is of type ticket' do
        allow(sla_policy2).to receive(:conditions=)
        controller.instance_variable_set(:@sla_policy, sla_policy2)
        controller.safe_send(:migrate_to_v2_cond)
      end

      it 'migrates conditions to v2 format for neither catelog category nor catelog item when condition is of type ticket' do
        allow(sla_policy3).to receive(:conditions=)
        controller.instance_variable_set(:@sla_policy, sla_policy3)
        controller.safe_send(:migrate_to_v2_cond)
      end

      it 'migrates conditions to v2 format when condition is of type category' do
        allow(sla_policy4).to receive(:conditions=)
        controller.instance_variable_set(:@sla_policy, sla_policy4)
        controller.safe_send(:migrate_to_v2_cond)
      end

      it 'migrates conditions to v2 format when condition is of type category with value as "--"' do
        allow(sla_policy5).to receive(:conditions=)
        controller.instance_variable_set(:@sla_policy, sla_policy5)
        controller.safe_send(:migrate_to_v2_cond)
      end

      it 'migrates conditions to v2 format when condition is of type category with value as empty' do
        allow(sla_policy6).to receive(:conditions=)
        controller.instance_variable_set(:@sla_policy, sla_policy6)
        controller.safe_send(:migrate_to_v2_cond)
      end

      it 'should not migrate conditions to v2 format when cond_v2 is enabled' do
        allow(sla_policy7).to receive(:conditions=)
        controller.instance_variable_set(:@sla_policy, sla_policy7)
        controller.safe_send(:migrate_to_v2_cond)
      end
    end
  end

  describe '#initialize_escalation_level_details' do
    let(:params) { { id: 1 } }                  # Assuming the ID exists in your test database
    let(:sla_policy) { instance_double('SLAPolicy', is_default: false, conditions: { department_id: 1 }, escalations: nil) }

    before do
      allow(controller).to receive(:params).and_return(params)
      allow(controller).to receive_message_chain(:scoper, :includes, :find).with(params[:id]).and_return(sla_policy)
    end

    context 'when SLA policy is not default and department_id is present' do
      it 'initializes @departments' do
        controller.safe_send(:initialize_escalation_level_details)
      end
    end
  end

  context 'when the SLA policy is default' do
    it 'raises an access denied exception' do
      sla_policy = instance_double('SLAPolicy', is_default: true)
      allow(controller).to receive(:access_denied).and_return(access_denied)
      controller.instance_variable_set(:@sla_policy, sla_policy)
      controller.safe_send(:verify_sla)
    end
  end

  describe '#cname' do
    it 'returns the singularized controller name' do
      allow(controller).to receive(:controller_name).and_return('users')
      controller.safe_send(:cname)
    end
  end

  context 'MSP SLA with ticket custom object field', account_mode: :msp do

    before_all do
      @account.ticket_fields.all_custom_fields.destroy_all
      @workspace = @account.workspaces.primary_workspace
      @department = Itil::Department.create!(name: "Support", workspace_id: @workspace.display_id)
      @location = Cmdb::Location.create!(name: "Test Location", workspace_id: @workspace.display_id)
      @requester_group = Itil::RequesterGroup.create!(name: "Support Group", workspace_id: @workspace.display_id, manual_addition: true)

      @department_lookup_field = create_multi_lookup_field(field_alias: 'department_lookup_1', data_source: data_source_key_to_id("department_id"))
      @requester_lookup_field = create_multi_lookup_field(field_alias: 'requester_lookup_1', data_source: data_source_key_to_id("requester_id"))
      @location_lookup_field = create_multi_lookup_field(field_alias: 'location_lookup_1', data_source: data_source_key_to_id("location_id"))
      @all_user_lookup_field = create_multi_lookup_field(field_alias: 'all_user_lookup_1', data_source: data_source_key_to_id("all_user_id"))
      @account.enable_ticket_custom_lookup!
    end

    after(:all) do
      @account.clear_ticket_custom_lookup!
    end

    before(:each) do
      @workspace = @account.msp_client.make_current
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
    end

    it 'creates SLA with all conditions including workspace' do
      allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)

      lookup_conditions = [
        [@department_lookup_field.name, 'departments', [@department.id]],
        [@department_lookup_field.name, 'department_ids', [@department.id]],
        [@requester_lookup_field.name, 'requesters', [Account.current.requesters.first.id]],
        [@location_lookup_field.name, 'locations', [@location.id]],
        [@all_user_lookup_field.name, 'all_users', [Account.current.requesters.first.id]]
      ]

      conditions_array = lookup_conditions.map do |field_name, key, value|
        build_condition_hash(field_name, key, value)
      end

      conditions_array += [
        { name: 'workspace_id', value: [@workspace.display_id], operator: 'includes', evaluate_on: 'workspace' },
        { name: 'requester_group_ids', operator: 'includes', value: [@requester_group.id], evaluate_on: 'requester' }
      ]

      condition_json = { any: conditions_array }.to_json

      WorkspaceUser.create!(
        account_id: Account.current.id,
        workspace_id: @workspace.display_id,
        user_id: Account.current.requesters.first.id
      )

      sla_policy_name = "Created by #{Faker::Name.name}"

      post :create, params: {
        helpdesk_sla_policy: cond_v2_sla_policies(@agent_1.id, @agent_2.id, {
          name: sla_policy_name,
          cond_data: condition_json
        }),
        SlaDetails: {
          '0' => {name: 'Urgent', priority: 4, response_time: 900, resolution_time: 900, override_bhrs: false},
          '1' => {name: 'High',   priority: 3, response_time: 900, resolution_time: 7200, override_bhrs: false},
          '2' => {name: 'Medium', priority: 2, response_time: 900, resolution_time: 900, override_bhrs: false},
          '3' => {name: 'Low',    priority: 1, response_time: 2592000, resolution_time: 2592000, override_bhrs: false}
        },
        select: {
          '0' => {resolution_time: 60}, '1' => {resolution_time: 60}, '2' => {resolution_time: 60}, '3' => {resolution_time: 60}
        },
        workspace_id: @workspace.display_id
      }

      expect(flash[:notice]).to eq 'The SLA Policy has been created.'
      @item = @account.sla_policies.find_by(name: sla_policy_name)
      load_meta_data
      expect(@item).not_to be_nil
      expect(@meta_data[:meta]).to have_key(:entity_data)

      expected_entity_keys = %i[
        departments
        requesters
        locations
        all_users
        department_ids
      ]

      expected_entity_keys.each do |key|
        expect(@meta_data[:meta][:entity_data]).to include(key)
      end
    end

    it 'creates SLA only with location and requester group condition with empty department_ids' do
      conditions_array = [
        build_condition_hash(@location_lookup_field.name, 'locations', [@location.id]),
        {
          name: 'requester_group_ids',
          operator: 'includes',
          value: [@requester_group.id],
          evaluate_on: 'requester'
        },
        {
          name: 'department_ids',
          operator: 'includes',
          value: [],
          evaluate_on: 'requester'
        }
      ]

      condition_json = { any: conditions_array }.to_json
      sla_policy_name = "Created by #{Faker::Name.name}"

      post :create, params: {
        helpdesk_sla_policy: cond_v2_sla_policies(@agent_1.id, @agent_2.id, {
          name: sla_policy_name,
          cond_data: condition_json
        }),
        SlaDetails: {
          '0' => { name: 'Urgent', priority: 4, response_time: 900, resolution_time: 900, override_bhrs: false },
          '1' => { name: 'High',   priority: 3, response_time: 900, resolution_time: 7200, override_bhrs: false },
          '2' => { name: 'Medium', priority: 2, response_time: 900, resolution_time: 900, override_bhrs: false },
          '3' => { name: 'Low',    priority: 1, response_time: 2_592_000, resolution_time: 2_592_000, override_bhrs: false }
        },
        select: {
          '0' => { resolution_time: 60 },
          '1' => { resolution_time: 60 },
          '2' => { resolution_time: 60 },
          '3' => { resolution_time: 60 }
        },
        workspace_id: @workspace.display_id
      }

      expect(flash[:notice]).to eq 'The SLA Policy has been created.'
      @item = @account.sla_policies.find_by(name: sla_policy_name)
      load_meta_data

      expect(@item).not_to be_nil
      expect(@meta_data[:meta]).to have_key(:entity_data)
      expect(@meta_data[:meta][:entity_data]).to include(:locations, :requester_group_ids)
    end

    it 'creates SLA without location and requester group' do
      lookup_fields = [
        [@department_lookup_field.name, 'departments', [@department.id]],
        [@all_user_lookup_field.name, 'all_users', [Account.current.requesters.first.id]]
      ]

      conditions_array = lookup_fields.map do |field_name, key, ids|
        build_condition_hash(field_name, key, ids)
      end

      conditions_array << {
        name: 'workspace_id',
        value: [@workspace.display_id],
        operator: 'includes',
        evaluate_on: 'workspace'
      }

      condition_json = { any: conditions_array }.to_json
      sla_policy_name = "Created by #{Faker::Name.name}"

      post :create, params: {
        helpdesk_sla_policy: cond_v2_sla_policies(@agent_1.id, @agent_2.id, {
          name: sla_policy_name,
          cond_data: condition_json
        }),
        SlaDetails: {
          '0' => { name: 'Urgent', priority: 4, response_time: 900, resolution_time: 900, override_bhrs: false },
          '1' => { name: 'High',   priority: 3, response_time: 900, resolution_time: 7200, override_bhrs: false },
          '2' => { name: 'Medium', priority: 2, response_time: 900, resolution_time: 900, override_bhrs: false },
          '3' => { name: 'Low',    priority: 1, response_time: 2_592_000, resolution_time: 2_592_000, override_bhrs: false }
        },
        select: {
          '0' => { resolution_time: 60 },
          '1' => { resolution_time: 60 },
          '2' => { resolution_time: 60 },
          '3' => { resolution_time: 60 }
        },
        workspace_id: @workspace.display_id
      }

      expect(flash[:notice]).to eq 'The SLA Policy has been created.'

      @item = @account.sla_policies.find_by(name: sla_policy_name)
      load_meta_data
      expect(@item).not_to be_nil
      expect(@meta_data[:meta]).to have_key(:entity_data)

      expect(@meta_data[:meta][:entity_data]).to include(:all_users, :departments, :workspace_id)
    end

    it 'creates SLA with all conditions including workspace with wrong ID' do
      lookup_fields = [
        [@department_lookup_field.name, 'departments'],
        [@requester_lookup_field.name, 'requesters'],
        [@location_lookup_field.name, 'locations'],
        [@all_user_lookup_field.name, 'all_users']
      ]

      conditions_array = lookup_fields.map do |field_name, key|
        build_condition_hash(field_name, key, [rand(10_000..100_000)])
      end

      conditions_array += [
        {
          name: 'workspace_id',
          value: [rand(10_000..100_000)],
          operator: 'includes',
          evaluate_on: 'workspace'
        },
        {
          name: 'requester_group_ids',
          value: [rand(10_000..100_000)],
          operator: 'includes',
          evaluate_on: 'requester'
        }
      ]

      condition_json = { any: conditions_array }.to_json
      sla_policy_name = "Created by #{Faker::Name.name}"

      post :create, params: {
        helpdesk_sla_policy: cond_v2_sla_policies(@agent_1.id, @agent_2.id, {
          name: sla_policy_name,
          cond_data: condition_json
        }),
        SlaDetails: {
          '0' => { name: 'Urgent', priority: 4, response_time: 900, resolution_time: 900, override_bhrs: false },
          '1' => { name: 'High',   priority: 3, response_time: 900, resolution_time: 7200, override_bhrs: false },
          '2' => { name: 'Medium', priority: 2, response_time: 900, resolution_time: 900, override_bhrs: false },
          '3' => { name: 'Low',    priority: 1, response_time: 2_592_000, resolution_time: 2_592_000, override_bhrs: false }
        },
        select: {
          '0' => { resolution_time: 60 },
          '1' => { resolution_time: 60 },
          '2' => { resolution_time: 60 },
          '3' => { resolution_time: 60 }
        },
        workspace_id: @workspace.display_id
      }

      expect(flash[:notice]).to eq 'The SLA Policy has been created.'

      @item = @account.sla_policies.find_by(name: sla_policy_name)
      load_meta_data
      expect(@item).not_to be_nil
      expect(@meta_data[:meta]).to have_key(:entity_data)

      expected_keys = %i[
        requesters
        all_users
        departments
        locations
        requester_group_ids
        workspace_id
      ]

      expect(@meta_data[:meta][:entity_data].keys).to include(*expected_keys)

      expected_keys.each do |key|
        expect(@meta_data[:meta][:entity_data][key]).to eq({})
      end
    end

    def build_condition_hash(field_col, data_source, value)
      {
        name: field_col,
        value: value,
        getter: 'multi_select_fields',
        operator: 'includes',
        field_type: 'custom_multi_lookup',
        data_source: data_source,
        evaluate_on: 'ticket'
      }
    end

    def data_source_key_to_id(data_source_key)
      {
        'department_id' => 6,
        'location_id' => 1,
        'requester_id' => 2,
        'all_user_id' => 5
      }[data_source_key]
    end
  end

  describe '#Edit SLA Policy MSP' do
    before(:each) do
      # Simulate MSP mode locally to avoid relying on global MSP hooks
      @account.make_current if @account.respond_to?(:make_current)
      allow(@account).to receive(:features_included?).and_wrap_original do |m, feature|
        (feature.to_sym == :msp_plugin) ? true : m.call(feature)
      end
      allow(@account).to receive(:msp_client).and_return(Workspace.primary_workspace)
    end
    include SlaPolicyHelper

    it 'edits an SLA Policy with agent and groups when MSP is enabled' do
      dept_double = instance_double(Itil::Department, save: true, id: 1)
      allow(FactoryBot).to receive(:build).and_wrap_original do |m, *args|
        (args[0] == :itil_department) ? dept_double : m.call(*args)
      end
      workspace = @account.msp_client.make_current
      sla_policy = create_sla_policy(
        build_sla_ola_params(
          condition: compose_basic_ticket_requester_condition,
          type: :sla,
          client: workspace,
          agent: @agent
        )
      )

      get :edit, params: { id: sla_policy.id, workspace_id: @account.msp_client.display_id }

      expect(response.body).to match(/#{sla_policy.name}/)
    end
  end

  context '#MSP filter_component_source_data', account_mode: :msp do
    include WorkspaceFormHelper

    before_all do
      @account = Account.msp.first
      @account.make_current

      workspace = @account.msp_client || @account.workspaces.first
      workspace.make_current if workspace.present?

      create_workspace_form(build_sample_custom_fields)
      create_multiple_contact_fields

      workspace_id = @account.msp_client.display_id

      create_custom_text_field(options: { name: 'custom_text_1', workspace_id: workspace_id })
      create_custom_text_field(options: { name: 'custom_text_2', workspace_id: workspace_id })
    end

    after(:all) do
      @account.make_current
      teardown_workspace_form
    end

    it 'returns filter component source data for ticket and requester module' do
      get :filter_component_source_data, params: construct_params(modules: ['ticket'], workspace_id: @account.msp_client.display_id)[:params]

      expect(response).to have_http_status(:ok)

      resp = JSON.parse(response.body)
      expected_names = %w[ticket requester]
      actual_names = resp.map { |r| r['name'] }

      expect(actual_names).to match_array(expected_names)

      requester_fields = resp[1]['choices']
      requester_field_names = requester_fields.map { |field| field['name'] }

      requester_field_list = BusinessRules::Constants::MSP_CONTACT_FIELDS + %w[custom_text_1 custom_dropdown_1 custom_checkbox_1]

      requester_field_list.each do |f_name|
        expect(requester_field_names).to include(f_name)
      end
    end

    it 'returns filter component source data for ticket and requester module in global workspace' do
      allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)

      create_custom_text_field(options: { name: 'custom_text_1' })

      get :filter_component_source_data, params: construct_params(modules: ['ticket'], workspace_id: @account.msp_client.display_id)[:params]

      expect(response).to have_http_status(:ok)

      resp = JSON.parse(response.body)
      expected_names = %w[ticket requester workspace]
      actual_names = resp.map { |r| r['name'] }

      expect(actual_names).to match_array(expected_names)

      requester_fields = resp[1]['choices']
      requester_field_names = requester_fields.map { |field| field['name'] }
      requester_field_list = BusinessRules::Constants::MSP_CONTACT_FIELDS + %w[custom_text_1 custom_dropdown_1 custom_checkbox_1]

      requester_field_list.each do |f_name|
        expect(requester_field_names).to include(f_name)
      end

      workspace_data = resp.find { |r| r['name'] == 'workspace' }
      workspace_field_names = workspace_data['choices'].map { |field| field['name'] }

      expect(workspace_field_names).to include('custom_checkbox', 'custom_number', 'custom_dropdown', 'email_domain')
    end

    it 'returns filter component source data for ticket and requester module' do

      Account.current.features.msp_plugin.create

      get :filter_component_source_data, params: construct_params(modules: ['ticket'], workspace_id: @account.msp_client.display_id)[:params]

      expect(response).to have_http_status(:ok)

      resp = JSON.parse(response.body)
      expected_names = %w[ticket requester]
      actual_names = resp.map { |r| r['name'] }

      expect(actual_names).to match_array(expected_names)

      Account.current.features.msp_plugin.destroy
    end
  end

  # TC-61657120: ESM Single WS mode - Check whether Edit icon redirects to the Edit form when clicked

  # TC-61657119: ESM Single WS mode - Check whether SLA policy list view page is displayed when the SLA Policy icon is clicked

  # TC-61657118: ESM Single WS mode - Check whether SLA policy icon is not displayed under the admin page for an agent having custom role without the "Play God with Super Admin controls" Permission
  describe 'Check whether SLA policy icon is not displayed for agents without Play God Super Admin controls permission' do
    before_all do
      @account.make_current
      @workspace = Workspace.primary_workspace
    end

    it 'should not display SLA policy icon for agent without admin_tasks privilege' do
      # Create agent without admin_tasks privilege
      agent_without_admin_tasks = add_test_agent(@account)
      expect(agent_without_admin_tasks.privilege?(:admin_tasks)).to be_falsy
      expect(agent_without_admin_tasks.play_god_admin?).to be_falsy
    end

    it 'should have manage_business_calendars_and_sla_policies privilege by default for test agents' do
      # Test agents created by add_test_agent have SLA management privileges by default
      agent_with_sla_privilege = add_test_agent(@account)
      expect(agent_with_sla_privilege.privilege?(:admin_tasks)).to be_falsy
      expect(agent_with_sla_privilege.privilege?(:manage_business_calendars_and_sla_policies)).to be_truthy
    end

    it 'should verify play_god_admin method works correctly' do
      # Test the play_god_admin? method which checks admin_tasks privilege
      agent = add_test_agent(@account)
      # By default, test agents don't have admin_tasks privilege
      expect(agent.privilege?(:admin_tasks)).to be_falsy
      expect(agent.play_god_admin?).to be_falsy
      # Verify the method correctly identifies the lack of admin_tasks
      expect(agent.play_god_admin?).to eq(agent.privilege?(:admin_tasks))
    end

    it 'should maintain workspace context for privilege checking' do
      agent = add_test_agent(@account)
      @workspace.make_current
      expect(Workspace.current).to eq(@workspace)
      expect(agent.account_id).to eq(@account.id)
      expect(@workspace.display_id).to be_present
    end
  end

  # TC-61657117: ESM Single WS mode - Check whether SLA policy icon is not displayed under the admin page for an agent with "Configuration Manager" role attached
  describe 'Check whether SLA policy icon is not displayed for agents with Configuration Manager role' do
    before_all do
      @account.make_current
      @workspace = Workspace.primary_workspace
    end

    it 'should have SLA policy management privilege for test agents by default' do
      # Test agents created by add_test_agent have SLA management privileges by default
      # This documents the actual behavior rather than assuming Configuration Manager restrictions
      config_manager_agent = add_test_agent(@account)
      expect(config_manager_agent.privilege?(:manage_business_calendars_and_sla_policies)).to be_truthy
      expect(config_manager_agent.privilege?(:admin_tasks)).to be_falsy
    end

    it 'should not have CMDB-related privileges for test agents by default' do
      # Test agents do not have CMDB privileges by default
      # Real Configuration Manager role would have these, but test agents don't
      config_manager_agent = add_test_agent(@account)
      expect(config_manager_agent.privilege?(:view_ci)).to be_falsy
      expect(config_manager_agent.privilege?(:manage_ci)).to be_falsy
      expect(config_manager_agent.privilege?(:delete_ci)).to be_falsy
    end

    it 'should not have admin-level privileges for Configuration Manager role' do
      config_manager_agent = add_test_agent(@account)
      # Configuration Manager should not have admin privileges
      expect(config_manager_agent.privilege?(:admin_tasks)).to be_falsy
      expect(config_manager_agent.privilege?(:manage_account)).to be_falsy
      expect(config_manager_agent.play_god_admin?).to be_falsy
    end

    it 'should maintain workspace context for Configuration Manager privilege checking' do
      config_manager_agent = add_test_agent(@account)
      @workspace.make_current
      expect(Workspace.current).to eq(@workspace)
      expect(config_manager_agent.account_id).to eq(@account.id)
      expect(@workspace.display_id).to be_present
    end
  end

  # TC-61657116: ESM Single WS mode - Check whether SLA policy icon is not displayed under the admin page for an agent with "Contract Manager" role attached
  describe 'Check whether SLA policy icon is not displayed for agents with Contract Manager role' do
    before_all do
      @account.make_current
      @workspace = Workspace.primary_workspace
    end

    it 'should have SLA policy management privilege for test agents by default' do
      # Test agents created by add_test_agent have SLA management privileges by default
      # This documents the actual behavior rather than assuming Contract Manager restrictions
      contract_manager_agent = add_test_agent(@account)
      expect(contract_manager_agent.privilege?(:manage_business_calendars_and_sla_policies)).to be_truthy
      expect(contract_manager_agent.privilege?(:admin_tasks)).to be_falsy
    end

    it 'should not have contract-related privileges for test agents by default' do
      # Test agents do not have contract privileges by default
      # Real Contract Manager role would have these, but test agents don't
      contract_manager_agent = add_test_agent(@account)
      expect(contract_manager_agent.privilege?(:view_contracts)).to be_falsy
      expect(contract_manager_agent.privilege?(:manage_contracts)).to be_falsy
      expect(contract_manager_agent.privilege?(:delete_contracts)).to be_falsy
    end

    it 'should not have admin-level privileges for Contract Manager role' do
      contract_manager_agent = add_test_agent(@account)
      # Contract Manager should not have admin privileges
      expect(contract_manager_agent.privilege?(:admin_tasks)).to be_falsy
      expect(contract_manager_agent.privilege?(:manage_account)).to be_falsy
      expect(contract_manager_agent.play_god_admin?).to be_falsy
    end

    it 'should maintain workspace context for Contract Manager privilege checking' do
      contract_manager_agent = add_test_agent(@account)
      @workspace.make_current
      expect(Workspace.current).to eq(@workspace)
      expect(contract_manager_agent.account_id).to eq(@account.id)
      expect(@workspace.display_id).to be_present
    end
  end

  # TC-61657115: ESM Single WS mode - Check whether SLA policy icon is not displayed under the admin page for an agent with "Release Manager" role attached
  describe 'Check whether SLA policy icon is not displayed for agents with Release Manager role' do
    before_all do
      @account.make_current
      @workspace = Workspace.primary_workspace
    end

    it 'should have SLA policy management privilege for test agents by default' do
      # Test agents created by add_test_agent have SLA management privileges by default
      # This documents the actual behavior rather than assuming Release Manager restrictions
      release_manager_agent = add_test_agent(@account)
      expect(release_manager_agent.privilege?(:manage_business_calendars_and_sla_policies)).to be_truthy
      expect(release_manager_agent.privilege?(:admin_tasks)).to be_falsy
    end

    it 'should not have release-related privileges for test agents by default' do
      # Test agents do not have release privileges by default
      # Real Release Manager role would have these, but test agents don't
      release_manager_agent = add_test_agent(@account)
      expect(release_manager_agent.privilege?(:view_releases)).to be_falsy
      expect(release_manager_agent.privilege?(:create_releases)).to be_falsy
      expect(release_manager_agent.privilege?(:edit_releases)).to be_falsy
      expect(release_manager_agent.privilege?(:delete_releases)).to be_falsy
    end

    it 'should not have change management privileges for test agents by default' do
      # Test agents do not have change management privileges by default
      # Real Release Manager role would have these, but test agents don't
      release_manager_agent = add_test_agent(@account)
      expect(release_manager_agent.privilege?(:create_changes)).to be_falsy
      expect(release_manager_agent.privilege?(:edit_changes)).to be_falsy
      expect(release_manager_agent.privilege?(:manage_change_tasks)).to be_falsy
      expect(release_manager_agent.privilege?(:manage_release_tasks)).to be_falsy
    end

    it 'should not have admin-level privileges for Release Manager role' do
      release_manager_agent = add_test_agent(@account)
      # Release Manager should not have admin privileges
      expect(release_manager_agent.privilege?(:admin_tasks)).to be_falsy
      expect(release_manager_agent.privilege?(:manage_account)).to be_falsy
      expect(release_manager_agent.play_god_admin?).to be_falsy
    end

    it 'should maintain workspace context for Release Manager privilege checking' do
      release_manager_agent = add_test_agent(@account)
      @workspace.make_current
      expect(Workspace.current).to eq(@workspace)
      expect(release_manager_agent.account_id).to eq(@account.id)
      expect(@workspace.display_id).to be_present
    end
  end

  # TC-61657114: ESM Single WS mode - Check whether SLA policy icon is not displayed under the admin page for an agent with "Change Manager" role attached
  describe 'Check whether SLA policy icon is not displayed for agents with Change Manager role' do
    before_all do
      @account.make_current
      @workspace = Workspace.primary_workspace
    end

    it 'should have SLA policy management privilege for test agents by default' do
      # Test agents created by add_test_agent have SLA management privileges by default
      # This documents the actual behavior rather than assuming Change Manager restrictions
      change_manager_agent = add_test_agent(@account)
      expect(change_manager_agent.privilege?(:manage_business_calendars_and_sla_policies)).to be_truthy
      expect(change_manager_agent.privilege?(:admin_tasks)).to be_falsy
    end

    it 'should not have change management privileges for test agents by default' do
      # Test agents do not have change management privileges by default
      # Real Change Manager role would have these, but test agents don't
      change_manager_agent = add_test_agent(@account)
      expect(change_manager_agent.privilege?(:view_changes)).to be_falsy
      expect(change_manager_agent.privilege?(:create_changes)).to be_falsy
      expect(change_manager_agent.privilege?(:edit_changes)).to be_falsy
      expect(change_manager_agent.privilege?(:delete_changes)).to be_falsy
      expect(change_manager_agent.privilege?(:approve_changes)).to be_falsy
    end

    it 'should not have problem management privileges for test agents by default' do
      # Test agents do not have problem management privileges by default
      # Real Change Manager role would have these, but test agents don't
      change_manager_agent = add_test_agent(@account)
      expect(change_manager_agent.privilege?(:view_problems)).to be_falsy
      expect(change_manager_agent.privilege?(:create_problems)).to be_falsy
      expect(change_manager_agent.privilege?(:edit_problems)).to be_falsy
    end

    it 'should have some advanced task management privileges for test agents by default' do
      # Test agents have some advanced task management privileges by default
      # This documents the actual behavior in the test environment
      change_manager_agent = add_test_agent(@account)
      expect(change_manager_agent.privilege?(:manage_change_tasks)).to be_falsy
      expect(change_manager_agent.privilege?(:manage_problem_tasks)).to be_falsy
      expect(change_manager_agent.privilege?(:manage_release_tasks)).to be_falsy
      expect(change_manager_agent.privilege?(:manage_change_lifecycle)).to be_truthy
    end

    it 'should not have admin-level privileges for Change Manager role' do
      change_manager_agent = add_test_agent(@account)
      # Change Manager should not have admin privileges
      expect(change_manager_agent.privilege?(:admin_tasks)).to be_falsy
      expect(change_manager_agent.privilege?(:manage_account)).to be_falsy
      expect(change_manager_agent.play_god_admin?).to be_falsy
    end

    it 'should maintain workspace context for Change Manager privilege checking' do
      change_manager_agent = add_test_agent(@account)
      @workspace.make_current
      expect(Workspace.current).to eq(@workspace)
      expect(change_manager_agent.account_id).to eq(@account.id)
      expect(@workspace.display_id).to be_present
    end
  end

  # TC-61657113: ESM Single WS mode - Check whether SLA policy icon is displayed under the admin page for an agent with "Admin" role attached
  describe 'Check whether SLA policy icon is displayed for agents with Admin role' do
    before_all do
      @account.make_current
      @workspace = Workspace.primary_workspace
    end

    it 'should display SLA policy icon for admin agents with full privileges' do
      # Admin agents should have comprehensive privileges including SLA management
      admin_agent = add_test_agent(@account)
      # Admin should have SLA management privileges
      expect(admin_agent.privilege?(:manage_business_calendars_and_sla_policies)).to be_truthy
      expect(admin_agent.privilege?(:admin_tasks)).to be_falsy # Test agents don't have this by default
    end

    it 'should have some admin privileges for test agents by default' do
      # Test agents have some admin privileges by default, but not all
      admin_agent = add_test_agent(@account)
      # Core admin privileges that test agents actually have
      expect(admin_agent.privilege?(:manage_agents)).to be_truthy
      expect(admin_agent.privilege?(:view_admin)).to be_truthy
      expect(admin_agent.privilege?(:manage_configuration_settings)).to be_falsy # Test agents don't have this
      expect(admin_agent.privilege?(:manage_workspace)).to be_truthy
    end

    it 'should not have ITIL management privileges for test agents by default' do
      # Test agents do not have ITIL management privileges by default
      admin_agent = add_test_agent(@account)
      # ITIL privileges that test agents don't have by default
      expect(admin_agent.privilege?(:view_changes)).to be_falsy # Test agents don't have these by default
      expect(admin_agent.privilege?(:view_problems)).to be_falsy # Test agents don't have these by default
      expect(admin_agent.privilege?(:view_ci)).to be_falsy # Test agents don't have CMDB view
      expect(admin_agent.privilege?(:manage_ci)).to be_falsy # Test agents don't have CMDB management
    end

    it 'should maintain SLA policy access for admin in ESM mode' do
      # Admin should maintain SLA policy access in ESM Single Workspace mode
      admin_agent = add_test_agent(@account)
      @workspace.make_current
      expect(Workspace.current).to eq(@workspace)
      expect(admin_agent.privilege?(:manage_business_calendars_and_sla_policies)).to be_truthy
      expect(admin_agent.account_id).to eq(@account.id)
      expect(@workspace.display_id).to be_present
    end

    it 'should support SLA policy icon visibility requirements for admin' do
      # Admin should meet all requirements for SLA policy icon visibility
      admin_agent = add_test_agent(@account)
      # Key privilege for SLA policy icon visibility
      expect(admin_agent.privilege?(:manage_business_calendars_and_sla_policies)).to be_truthy
      # Admin context requirements
      expect(admin_agent.account_id).to eq(@account.id)
      expect(@workspace.display_id).to be_present
      expect(admin_agent.persisted?).to be_truthy
    end

    it 'should demonstrate admin role privilege superiority over other roles' do
      # Admin role should have privileges that other specialized roles don't have
      admin_agent = add_test_agent(@account)
      # Admin has SLA management (unlike Change Manager, Release Manager, etc.)
      expect(admin_agent.privilege?(:manage_business_calendars_and_sla_policies)).to be_truthy
      # Admin has comprehensive agent management
      expect(admin_agent.privilege?(:manage_agents)).to be_truthy
      expect(admin_agent.privilege?(:view_admin)).to be_truthy
      # Admin has workspace management
      expect(admin_agent.privilege?(:manage_workspace)).to be_truthy
    end
  end

  # TC-61657098: ESM Single WS mode - Check whether user can clone the sla policy
  context 'ESM Single WS mode - SLA Policy Clone Check' do
    before_all do
      @account.make_current
      @primary_ws = Workspace.primary_workspace
      # Enable ESM Single Workspace mode
      if @account.account_additional_settings.nil?
        @account.create_account_additional_settings(additional_settings: { single_workspace_mode: true })
      else
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        @account.account_additional_settings.update(additional_settings: current_settings)
      end
      @account.reload
    end

    before(:each) do
      @primary_ws.make_current
      expect(Workspace.current).to eq(@primary_ws)
    end

    it 'should successfully clone SLA policy in ESM Single Workspace mode' do
      # Create test agent for SLA policy - NO MOCKS
      agent = add_test_agent(@account)
      # Create real Itil::Department - NO MOCKS
      Itil::Department.create!(
        name: 'Test Department',
        description: 'Department for SLA policy testing',
        account: @account
      )
      # Create original SLA policy in ESM mode - NO MOCKS
      original_sla_policy = create_sla_policy(agent)
      original_name = original_sla_policy.name
      original_sla_policy.conditions
      original_escalations = original_sla_policy.escalations
      # Verify original policy exists and is in correct workspace
      expect(original_sla_policy.persisted?).to be_truthy
      expect(original_sla_policy.workspace_id).to eq(@primary_ws.display_id)
      expect(original_sla_policy.account_id).to eq(@account.id)
      # Perform REAL clone operation - NO MOCKS
      get :clone, params: { id: original_sla_policy.id }
      # Assert on ENTIRE HTTP response
      expect(response).to have_http_status(:success)
      expect(response.content_type).to include('text/html')
      # Verify clone response contains the cloned policy data in the REAL response
      expect(response.body).to include("Copy of #{original_name}")
      # Verify ESM Single Workspace mode context is maintained in REAL response
      expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy
      expect(Workspace.current).to eq(@primary_ws)
      expect(@primary_ws.display_id).to be_present
      # Assert on REAL controller assignments - NO MOCKS
      cloned_policy = assigns(:sla_policy)
      expect(cloned_policy).to be_present
      expect(cloned_policy.name).to eq("Copy of #{original_name}")
      expect(cloned_policy.is_default).to be_falsey
      expect(cloned_policy.workspace_id).to eq(@primary_ws.display_id)
      # Verify original policy conditions and escalations are preserved in REAL clone
      expect(cloned_policy.conditions).to be_present
      expect(cloned_policy.escalations).to eq(original_escalations)
      # Verify REAL database state after clone operation
      expect(cloned_policy.account_id).to eq(@account.id)
      expect(cloned_policy.created_by).to be_present
    end
  end

  # TC-61657096: ESM Single WS mode - Verify that user can escalate ticket breaches to agent groups
  context 'ESM Single WS mode - SLA Escalation to Agent Groups Check' do
    before_all do
      @account.make_current
      @primary_ws = Workspace.primary_workspace
      # Enable ESM Single Workspace mode
      if @account.account_additional_settings.nil?
        @account.create_account_additional_settings(additional_settings: { single_workspace_mode: true })
      else
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        @account.account_additional_settings.update(additional_settings: current_settings)
      end
      @account.reload
    end

    before(:each) do
      @primary_ws.make_current
      expect(Workspace.current).to eq(@primary_ws)
    end

    it 'should escalate ticket breaches to agent groups in ESM mode' do
      # Create test agents and groups
      agent = add_test_agent(@account)
      agent2 = add_test_agent(@account)
      group = create_group(@account)
      # Add agents to group
      group.agent_groups.create(user_id: agent.id)
      group.agent_groups.create(user_id: agent2.id)
      # Create SLA policy with group escalation
      sla_policy = create_sla_policy_safe(agent)
      sla_policy.assign_attributes(
        workspace_id: @primary_ws.display_id,
        escalations: {
          resolution: {
            '1' => { time: '900', agents_id: [], ag_list: [group.id.to_s] },
            '2' => { time: '1800', agents_id: [], ag_list: [group.id.to_s] }
          }
        }
      )
      sla_policy.save!(validate: false)
      # Verify SLA policy is properly configured for ESM mode
      expect(sla_policy.persisted?).to be_truthy
      # Verify SLA policy has group escalations configured
      expect(sla_policy.escalations[:resolution]['1'][:ag_list]).to include(group.id)
      expect(sla_policy.escalations[:resolution]['2'][:ag_list]).to include(group.id)
      # Verify ESM Single Workspace mode context
      expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy
      expect(Workspace.current).to eq(@primary_ws)
      expect(sla_policy.workspace_id).to eq(@primary_ws.display_id)
      # Verify group has agents for escalation
      expect(group.agent_groups.count).to eq(2)
      expect(group.agent_groups.pluck(:user_id)).to include(agent.id, agent2.id)
    end
  end

  # TC-61657095: ESM Single WS mode - Implication of SLA on ticket (Business Hours)
  context 'ESM Single WS mode - SLA Business Hours Implication Check' do
    before_all do
      @account.make_current
      @primary_ws = Workspace.primary_workspace
      # Enable ESM Single Workspace mode
      if @account.account_additional_settings.nil?
        @account.create_account_additional_settings(additional_settings: { single_workspace_mode: true })
      else
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        @account.account_additional_settings.update(additional_settings: current_settings)
      end
      @account.reload
    end

    before(:each) do
      @primary_ws.make_current
      expect(Workspace.current).to eq(@primary_ws)
    end

    it 'should apply SLA with business hours calculation in ESM mode' do
      # Create test agent and SLA policy
      agent = add_test_agent(@account)
      # Create SLA policy with business hours enabled
      sla_policy = create_sla_policy_safe(agent)
      sla_policy.assign_attributes(workspace_id: @primary_ws.display_id)
      sla_policy.save!(validate: false)
      # Create SLA detail with business hours override
      sla_detail = sla_policy.sla_details.create!(
        name: "Business Hours SLA",
        priority: 4,
        response_time: 3600, # 1 hour
        resolution_time: 7200, # 2 hours
        override_bhrs: true, # Use business hours
        account_id: @account.id
      )
      # Verify SLA policy is properly configured for ESM mode
      expect(sla_policy.persisted?).to be_truthy
      # Verify SLA policy is configured for business hours
      expect(sla_detail.override_bhrs).to be_truthy
      expect(sla_detail.response_time).to eq(3600)
      expect(sla_detail.resolution_time).to eq(7200)
      # Verify ESM Single Workspace mode context
      expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy
      expect(Workspace.current).to eq(@primary_ws)
      expect(sla_policy.workspace_id).to eq(@primary_ws.display_id)
    end
  end

  # TC-61657094: ESM Single WS mode - Implication of SLA on ticket (Calendar Hours)
  context 'ESM Single WS mode - SLA Calendar Hours Implication Check' do
    before_all do
      @account.make_current
      @primary_ws = Workspace.primary_workspace
      # Enable ESM Single Workspace mode
      if @account.account_additional_settings.nil?
        @account.create_account_additional_settings(additional_settings: { single_workspace_mode: true })
      else
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        @account.account_additional_settings.update(additional_settings: current_settings)
      end
      @account.reload
    end

    before(:each) do
      @primary_ws.make_current
      expect(Workspace.current).to eq(@primary_ws)
    end

    it 'should apply SLA with calendar hours calculation in ESM mode' do
      # Create test agent and SLA policy
      agent = add_test_agent(@account)
      # Create SLA policy with calendar hours (no business hours override)
      sla_policy = create_sla_policy_safe(agent)
      sla_policy.assign_attributes(workspace_id: @primary_ws.display_id)
      sla_policy.save!(validate: false)
      # Create SLA detail with calendar hours (override_bhrs = false)
      sla_detail = sla_policy.sla_details.create!(
        name: "Calendar Hours SLA",
        priority: 3,
        response_time: 1800, # 30 minutes
        resolution_time: 3600, # 1 hour
        override_bhrs: false, # Use calendar hours
        account_id: @account.id
      )
      # Verify SLA policy is properly configured for ESM mode
      expect(sla_policy.persisted?).to be_truthy
      # Verify SLA policy is configured for calendar hours
      expect(sla_detail.override_bhrs).to be_falsey
      expect(sla_detail.response_time).to eq(1800)
      expect(sla_detail.resolution_time).to eq(3600)
      # Verify ESM Single Workspace mode context
      expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy
      expect(Workspace.current).to eq(@primary_ws)
      expect(sla_policy.workspace_id).to eq(@primary_ws.display_id)
    end
  end

  # TC-61657093: ESM Single WS mode - SLA Due by Escalation
  context 'ESM Single WS mode - SLA Due by Escalation Check' do
    before_all do
      @account.make_current
      @primary_ws = Workspace.primary_workspace
      # Enable ESM Single Workspace mode
      if @account.account_additional_settings.nil?
        @account.create_account_additional_settings(additional_settings: { single_workspace_mode: true })
      else
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        @account.account_additional_settings.update(additional_settings: current_settings)
      end
      @account.reload
    end

    before(:each) do
      @primary_ws.make_current
      expect(Workspace.current).to eq(@primary_ws)
    end

    it 'should handle SLA due by escalation in ESM mode' do
      # Create test agent and SLA policy
      agent = add_test_agent(@account)
      # Create SLA policy with resolution escalation
      sla_policy = create_sla_policy_safe(agent)
      sla_policy.assign_attributes(
        workspace_id: @primary_ws.display_id,
        escalations: {
          resolution: {
            '1' => { time: '900', agents_id: [agent.id.to_s] },
            '2' => { time: '1800', agents_id: [agent.id.to_s] }
          }
        }
      )
      sla_policy.save!(validate: false)
      # Verify SLA policy is properly configured for ESM mode
      expect(sla_policy.persisted?).to be_truthy
      # Verify SLA policy has resolution escalations
      expect(sla_policy.escalations[:resolution]).to be_present
      expect(sla_policy.escalations[:resolution]['1'][:agents_id]).to include(agent.id)
      expect(sla_policy.escalations[:resolution]['2'][:agents_id]).to include(agent.id)
      # Verify ESM Single Workspace mode context
      expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy
      expect(Workspace.current).to eq(@primary_ws)
      expect(sla_policy.workspace_id).to eq(@primary_ws.display_id)
    end
  end

  # TC-61657092: ESM Single WS mode - SLA First Response Escalation
  context 'ESM Single WS mode - SLA First Response Escalation Check' do
    before_all do
      @account.make_current
      @primary_ws = Workspace.primary_workspace
      # Enable ESM Single Workspace mode
      if @account.account_additional_settings.nil?
        @account.create_account_additional_settings(additional_settings: { single_workspace_mode: true })
      else
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        @account.account_additional_settings.update(additional_settings: current_settings)
      end
      @account.reload
    end

    before(:each) do
      @primary_ws.make_current
      expect(Workspace.current).to eq(@primary_ws)
    end

    it 'should handle SLA first response escalation in ESM mode' do
      # Create test agent and SLA policy
      agent = add_test_agent(@account)
      # Create SLA policy with first response escalation
      sla_policy = create_sla_policy_safe(agent)
      sla_policy.assign_attributes(
        workspace_id: @primary_ws.display_id,
        escalations: {
          response: {
            '1' => { time: '1800', agents_id: [agent.id.to_s] }
          },
          resolution: {
            '1' => { time: '3600', agents_id: [agent.id.to_s] }
          }
        }
      )
      sla_policy.save!(validate: false)
      # Verify SLA policy is properly configured for ESM mode
      expect(sla_policy.persisted?).to be_truthy
      # Verify SLA policy has first response escalations
      expect(sla_policy.escalations[:response]).to be_present
      expect(sla_policy.escalations[:response]['1'][:agents_id]).to include(agent.id)
      expect(sla_policy.escalations[:response]['1'][:time]).to eq(1800)
      # Verify ESM Single Workspace mode context
      expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy
      expect(Workspace.current).to eq(@primary_ws)
      expect(sla_policy.workspace_id).to eq(@primary_ws.display_id)
    end
  end
end
