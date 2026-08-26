require 'spec_helper'

RSpec.describe Admin::QuestsController do
  include QuestHelper
  include WorkspaceHelper
  include TicketHelper

  setup :activate_authlogic

  before(:each) do
    quest_data = {:value=>"4", :date=>"4"}
    @new_quest = create_article_quest(@account, quest_data)
    login_admin
  end

  it "should display the quest index page" do
    get :index
    response.body.should =~ /redirected/
    response.should redirect_to("/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/gamification#quests")
  end

  it "should render new quest" do
    get :new
    response.body.should =~ /New Quest/
    response.body.should =~ /Quest type/
    expect(response).to be_successful
  end

  it "should create new quest" do
    quest_data = [{ :value => "3",:date => "2" }].to_json  
    post :create, params: { quest: { category: Gamification::Quests::Constants::GAME_TYPE_KEYS_BY_TOKEN[:ticket], badge_id: '45', points: '70', name: 'Quicker man!',
                             description: 'Resolve 3 tickets in a span of 1 day and matching these conditions.On successful completion of the quest you can unlock Minute-man badge and 70 bonus points.' },
                    quest_data_date: '2', filter_data: '', quest_data: quest_data
    }
    flash[:notice].should eql "The quest has been created."  
    quest = @account.quests.find_by(badge_id: 45)
    quest.should be_an_instance_of(Quest)
    response.should redirect_to "/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/gamification#quests"
  end

  it "should not create new quest without quest_name" do
    before_count = @account.quests.count
    quest_data = [{ :value => "34",:date => "3" }].to_json  
    post :create, params: { quest: { category: Gamification::Quests::Constants::GAME_TYPE_KEYS_BY_TOKEN[:ticket], badge_id: '1', points: '90', name: '',
                             description: 'Resolve 34 tickets in a span of 2 day and matching these conditions.On successful completion of the quest you can unlock Minute-man badge and 70 bonus points.' },
                    quest_data_date: '3', filter_data: '', quest_data: quest_data
    }
    response.body.should =~ /New Quest/
    @account.reload
    after_count = @account.quests.count
    before_count.should eql after_count
    expect(response).to be_successful
  end

  it "should edit the quest" do
    get :edit, params: { id: @new_quest.id }
    response.body.should =~ /#{@new_quest.name}/
    response.body.should =~ /#{@new_quest.points}/
    expect(response).to be_successful
  end

  it "should update the quest" do
    quest_data = [{ :value => "7",:date => "5" }].to_json
    put :update, params: { id: @new_quest.id,
                   quest: { category: Gamification::Quests::Constants::GAME_TYPE_KEYS_BY_TOKEN[:solution], badge_id: '41', points: '250', name: "Customer's Article man!",
                             description: "Create 7 knowledge base article in a span of 2 week and matching these conditions.On successful completion of the quest you can unlock Flag bearer badge and 340 bonus points." },
                   quest_data_date: '5', filter_data: '', filter: 'end', name: '-1', quest_data: quest_data
    }
    response.body.should =~ /redirected/
    @new_quest.reload
    @new_quest.name.should eql "Customer's Article man!"
    @new_quest.points.should eql(250)
    @new_quest.quest_data.first[:value].should eql "7"
    @new_quest.quest_data.first[:date].should eql "5"
  end

  it "should sanitize quest name and description" do
    create_quest_data = { value: "4", date: "4"}
    @quest1 = create_article_quest(@account, create_quest_data)
    updated_quest_name = 'Test quest \"><<img onerror=alert(4) src>'
    updated_quest_description = 'Test description updated \"><<img onerror=alert(6) src>'
    quest_data = [{ value: '7', date: '5' }].to_json
    put :update, params: { id: @quest1.id,
                   quest: { category: Gamification::Quests::Constants::GAME_TYPE_KEYS_BY_TOKEN[:solution], badge_id: '41', points: '250', name: updated_quest_name,
                            description: updated_quest_description
                            },
                   quest_data_date: '5', filter_data: '', filter: 'end', name: '-1', quest_data: quest_data
    }
    response.body.should =~ /redirected/
    @quest1.reload
    @quest1.name.should_not include('<<img onerror=alert(4) src>')
    @quest1.description.should_not include('<<img onerror=alert(6) src>')
  end

  it "should not update the quest without badge_id" do
    initial_name = @new_quest.name
    initial_value = @new_quest.quest_data.first[:value]
    quest_data = [{ :value => "10",:date => "5" }].to_json
    put :update, params: { id: @new_quest.id,
                   quest: { category: Gamification::Quests::Constants::GAME_TYPE_KEYS_BY_TOKEN[:solution], badge_id: '', points: '250', name: 'Article man!',
                             description: 'Create 10 knowledge base article in a span of 2 week and matching these conditions.On successful completion of the quest you can unlock Flag bearer badge and 340 bonus points.'
                   },
                   quest_data_date: '5', filter_data: '', filter: 'end', name: '-1', quest_data: quest_data
    }
    response.body.should_not =~ /redirected/
    @new_quest.reload
    response.body.should =~ /Please select a badge./
    @new_quest.name.should_not eql "Article man!"
    @new_quest.name.should eql initial_name
    @new_quest.quest_data.first[:value].should_not eql "10"
    @new_quest.quest_data.first[:value].should eql "#{initial_value}"
  end

  it 'should not update when xss payload passed for quest data' do
    quest_data = { value: "10", date: "5" }
    quest = create_article_quest(@account, quest_data)
    xss_quest_data = [{ value: "</script><script>alert(document.cookie)</script>", date: "</script><script>alert(document.cookie)</script>" }].to_json
    put :update, params: { id: quest.id,
                   quest: { category: Gamification::Quests::Constants::GAME_TYPE_KEYS_BY_TOKEN[:solution], badge_id: '41', points: '250', name: Faker::Lorem.characters(number: 10),
                            description: Faker::Lorem.characters(number: 20)
                            },
                   quest_data_date: '5', filter_data: '', filter: 'end', name: '-1', quest_data: xss_quest_data
    }
    response.body.should_not =~ /redirected/
    response.body.should =~ /Please populate number of Solutions./
    response.body.should =~ /Unable to perform the action due to suspicious phishing activity./
  end

  it "should inactivate the quest" do
    @new_quest.active = true
    @new_quest.save
    put :toggle, params: { id: @new_quest.id }
    @new_quest.reload
    @new_quest.active.should be_falsey
  end

  it "should activate the quest" do
    @new_quest.active = false
    @new_quest.save
    put :toggle, params: { id: @new_quest.id }
    @new_quest.reload
    @new_quest.active.should be_truthy
  end

  it "should not update when xss payload passed for quest data for ticket" do
    quest_name = Faker::Lorem.characters(number: 10)
    xss_val = "</script><script>alert(document.cookie)</script>1"
    quest_data = [{ value: "34", date: "3" }].to_json
    post :create, params: { quest: { category: Gamification::Quests::Constants::GAME_TYPE_KEYS_BY_TOKEN[:ticket], badge_id: '1', points: '90', name: quest_name,
                             description: 'Resolve 34 tickets in a span of 2 day and matching these conditions.On successful completion of the quest you can unlock Minute-man badge and 70 bonus points.' },
                    quest_data_date: '3', filter_data: [{"name": "priority", "operator": "is", "value": xss_val}].to_json, quest_data: quest_data
    }
    @account.quests.find_by(name: quest_name).filter_data[:actual_data][0][:value].should be_eql RailsFullSanitizer.sanitize(xss_val)
    response.should redirect_to "/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/gamification#quests"
  end

  it "should not update when xss payload passed for quest data for ticket lookupfield" do
    allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(primary: true))
    primary_ws_lookupfield = create_asset_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: Workspace.current.display_id})
    primary_ws_lookupfield.field_options = primary_ws_lookupfield.field_options.with_indifferent_access
    primary_ws_lookupfield.save
    quest_name = Faker::Lorem.characters(number: 10)
    xss_val = "</script><script>alert(document.cookie)</script>1"
    quest_data = [{ value: "34", date: "3" }].to_json
    post :create, params: { quest: { category: Gamification::Quests::Constants::GAME_TYPE_KEYS_BY_TOKEN[:ticket], badge_id: '1', points: '90', name: quest_name,
                             description: quest_name },
                    quest_data_date: '3', filter_data: [{"name": "#{primary_ws_lookupfield.prefered_ff_col}", "operator": "includes", "value": xss_val}].to_json, quest_data: quest_data
    }
    @account.quests.find_by(name: quest_name).filter_data[:actual_data][0][:value].should be_eql RailsFullSanitizer.sanitize(xss_val)
    response.should redirect_to "/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/gamification#quests"

  end

  it "should  update when lookup field array passed for quest data for ticket" do
    allow(Workspace).to receive(:current).and_return(@account.workspaces.find_by(primary: true))
    primary_ws_lookupfield = create_asset_ticket_lookup_field({field_alias: @field_alias_lf, workspace_id: Workspace.current.display_id})
    primary_ws_lookupfield.field_options = primary_ws_lookupfield.field_options.with_indifferent_access
    primary_ws_lookupfield.save
    quest_name = Faker::Lorem.characters(number: 10)
    lookup_val = [@account.config_items.last.ci_type_id]
    quest_data = [{ value: "34", date: "3" }].to_json
    post :create, params: { quest: { category: Gamification::Quests::Constants::GAME_TYPE_KEYS_BY_TOKEN[:ticket], badge_id: '1', points: '90', name: quest_name,
                             description: quest_name },
                    quest_data_date: '3', filter_data: [{"name": "#{primary_ws_lookupfield.prefered_ff_col}", "operator": "includes", "value": lookup_val}].to_json, quest_data: quest_data
    }
    expect(@account.quests.find_by(name: quest_name).filter_data[:actual_data][0][:value].include?(@account.config_items.last.ci_type_id.to_s)).to be(true)
    response.should redirect_to "/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/gamification#quests"

  end
end