# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join("spec/support/workspaces_helper.rb"))

describe Admin::GamificationController do
  include WorkspaceHelper
  include ControllerTestHelper
  include WorkspacesHelper

  setup :activate_authlogic

  before_all do
    @now = (Time.now.to_f * 1000).to_i
  end

  before(:each) do
    login_admin
  end

  it 'should display arcade index page with gamification_enabled' do
    @account.features.gamification_enable.create
    get :index
    expect(response).to be_successful
  end

  it 'should update the Gamification' do
    scr = [20, 5, -10, 5, 25, -15]
    pts = [500, 3550, 10000, 30000, 55000, 110000]
    put :update_game, params: {
      scoreboard_ratings: {  '0' => {score: scr[0], resolution_speed: '1', id: '1'},
                  '1' => {score: scr[1], resolution_speed: '2', id: '2'},
                  '2' => {score: scr[2], resolution_speed: '3', id: '3'},
                  '3' => {score: scr[3], resolution_speed: '101', id: '4'},
                  '4' => {score: scr[4], resolution_speed: '102', id: '5'},
                  '5' => {score: scr[5], resolution_speed: '103', id: '6'}
                  },
      scoreboard_levels: {  '0' => {points: pts[0], id: '1'},
                  '1' => {points: pts[1], id: '2'},
                  '2' => {points: pts[2], id: '3'},
                  '3' => {points: pts[3], id: '4'},
                  '4' => {points: pts[4], id: '5'},
                  '5' => {points: pts[5], id: '6'}
                  }
    }
    flash[:notice].should eql 'Gamification settings has been successfully updated.'
    for i in 1..6 do
      @account.scoreboard_ratings.find(i).score.should eql scr[i - 1]
      @account.scoreboard_levels.find(i).points.should eql pts[i - 1]
    end
    response.should redirect_to('/ws/2/admin/gamification')
  end

  it 'should inactivate the Gamification' do
    @account.features.gamification_enable.create
    @account.reset_feature_from_cache_variable
    post :toggle
    @account.reset_feature_from_cache_variable
    @account.features_included?(:gamification_enable).should be_falsey
  end

  it 'should display arcade page with gamification_disabled' do
    @account.features.gamification_enable.destroy
    get :index
    expect(response).to be_successful
  end

  it 'should activate the Gamification' do
    Account.current.features.gamification_enable.destroy
    post :toggle
    Account.current.reset_feature_from_cache_variable
    Account.current.features_included?(:gamification_enable).should be_truthy
  end

  it 'should not update the scoreboard_ratings and throw error' do
    allow_any_instance_of(ScoreboardRating).to receive(:update_attribute).and_return(false)
    put :update_game, params: {
      scoreboard_ratings: {  '0' => {score: 20, resolution_speed: '1', id: '1'}
                  },
      scoreboard_levels: {  '0' => {points: 500, id: '1'}}
    }
    flash[:error].should eql 'Error while updating gamification settings.'
  end

  it 'should not update the ScoreboardLevel and throw error' do
    allow_any_instance_of(ScoreboardLevel).to receive(:update_attribute).and_return(false)
    put :update_game, params: {
      scoreboard_ratings: {  '0' => {score: 20, resolution_speed: '1', id: '1'}
                  },
      scoreboard_levels: {  '0' => {points: 500, id: '1'}}
    }
    flash[:error].should eql 'Error while updating gamification settings.'
  end

  context 'without required permission' do
    it 'should throw access denied during toggle in single ws mode' do
      Account.current.features.gamification_enable.destroy
      user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: Role.find_by(name: 'IT Agent').id }]}).user
      login_as(user)
      post :toggle
      Account.current.reset_feature_from_cache_variable
      Account.current.features_included?(:gamification_enable).should be_falsey
    end

    it 'should throw access denied during toggle' do
      Account.current.features.gamification_enable.destroy
      new_it_ws = create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] })
      role = create_role(name: "role_withAccess_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets])
      user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role.id, workspace_id: new_it_ws.display_id}]}).user
      login_as(user)
      @request.cookies['current_workspace_id'] = new_it_ws.display_id
      post :toggle
      Account.current.reset_feature_from_cache_variable
      Account.current.features_included?(:gamification_enable).should be_falsey
    end
  end

  context 'with required permission' do
    it 'should be able to toggle the leaderboard configuration' do
      Account.current.features.gamification_enable.destroy
      new_it_ws = create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] })
      role = create_role(name: "role_withAccess_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets configure_gamification])
      user = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{ role_id: role.id, workspace_id: new_it_ws.display_id }]}).user
      add_agent_to_workspace(user, privilege_list: (%w[manage_tickets configure_gamification]), workspace_display_id: new_it_ws.display_id)
      login_as(user)
      user.make_current
      @request.cookies['current_workspace_id'] = new_it_ws.display_id
      allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
      allow_any_instance_of(User).to(receive(:privilege?).with(:configure_gamification, nil, options: { account_level_access: true }).and_return(true))
      post :toggle
      Account.current.reset_feature_from_cache_variable
      Account.current.features_included?(:gamification_enable).should be_truthy
    end
  end

end
