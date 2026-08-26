# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('spec/support/helpdesk/api_quests_helper.rb')
require Rails.root.join('spec/support/helpdesk/api_leaderboard_helper.rb')

module Helpdesk
  RSpec.describe ApiLeaderboardController, type: :controller, v2_controller: true do
    include ApiLeaderboardHelper
    include JsonPattern
    include ApiQuestsHelper
    include WorkspaceHelper

    before_all do
      @account.add_feature(:gamification) unless @account.features_included?(:gamification)
      @account.add_feature(:gamification_enable) unless @account.features_included?(:gamification_enable)
      @account.support_scores.destroy_all
      create_agents_and_groups
      create_quests
      set_start_and_end
      create_support_scores
    end

    before do
      setup
      setup_spec
    end

    def setup_spec
      @account.reload
      @account.add_feature(:gamification)
      @account.add_feature(:gamification_enable)
      key = MemcacheKeys.key(:features_list, @account.id)
      MemcacheKeys.delete_from_cache(key)
      @agent.make_current
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      build_user_achieved_quest
      build_quest
    end

    it 'test_agents with esm' do
      allow_any_instance_of(Helpdesk::ApiLeaderboardController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(Helpdesk::ApiLeaderboardController).to receive(:check_privilege).and_return(true)
      Account.current.support_scores.create({workspace_id: Workspace.primary_workspace_display_id, user_id: @agent.id, score_trigger: Gamification::Scoreboard::Constants::UNHAPPY_CUSTOMER })
      get :agents, params: controller_params(workspace_id: Workspace.primary_workspace_display_id, category: 'mvp', date_range: '3_months_ago')[:params]
    end

    it 'test_groups with esm' do
      allow_any_instance_of(Helpdesk::ApiLeaderboardController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(Helpdesk::ApiLeaderboardController).to receive(:check_privilege).and_return(true)
      Account.current.support_scores.create({workspace_id: Workspace.primary_workspace_display_id, user_id: @agent.id, score_trigger: Gamification::Scoreboard::Constants::UNHAPPY_CUSTOMER })
      get :groups, params: controller_params(workspace_id: Workspace.primary_workspace_display_id, category: 'mvp', date_range: '3_months_ago')[:params]
    end

    it 'test_agent_groups with esm' do
      allow_any_instance_of(Helpdesk::ApiLeaderboardController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(Helpdesk::ApiLeaderboardController).to receive(:check_privilege).and_return(true)

      Account.current.support_scores.create({workspace_id: Workspace.primary_workspace_display_id, user_id: @agent.id, score_trigger: Gamification::Scoreboard::Constants::UNHAPPY_CUSTOMER })
      get :group_agents, params: controller_params(id: @account.groups.first.id, workspace_id: Workspace.primary_workspace_display_id, category: 'mvp', date_range: '3_months_ago')[:params]
    end

    def meta_match(meta, results)
      assert_equal(meta['total_items'], results.total_entries)
      assert_equal(meta['total_pages'], results.total_pages)
      assert_equal(meta['current_page'], results.current_page.to_i)
    end
    it 'agents leaderboard with invalid params' do
      get(:agents, params: controller_params(xyz: 'abc')[:params])
      assert_response(400)
      match_json([bad_request_error_pattern(:xyz, :invalid_field, message: 'Unexpected/invalid field in request')])
    end
    it 'agents leaderboard with invalid datatype params' do
      get(:agents, params: controller_params(page: 'pqr', per_page: 120, category: 'zoom', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern('page', :datatype_mismatch, expected_data_type: 'Positive Integer'), bad_request_error_pattern('per_page', :per_page_invalid, max_value: 100, code: :invalid_value), bad_request_error_pattern(:category, nil, append_msg: I18n.t('validation.invalid_category'), code: :invalid_value), bad_request_error_pattern(:date_range, :missing_field)])
    end
    it 'groups leaderboard with invalid datatype params' do
      get(:groups, params: controller_params(page: 'pqr', per_page: 120, date_range: '7_months_ago', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern('page', :datatype_mismatch, expected_data_type: 'Positive Integer'), bad_request_error_pattern('per_page', :per_page_invalid, max_value: 100, code: :invalid_value), bad_request_error_pattern(:date_range, nil, append_msg: I18n.t('validation.invalid_date_range'), code: :invalid_value), bad_request_error_pattern(:category, :missing_field)])
    end
    it 'group agents leaderboard with invalid datatype params' do
      get(:group_agents, params: controller_params(page: 'pqr', per_page: 120, category: 'zoom', date_range: '7_months_ago', id: 'def', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern('page', :datatype_mismatch, expected_data_type: 'Positive Integer'), bad_request_error_pattern('per_page', :per_page_invalid, max_value: 100, code: :invalid_value), bad_request_error_pattern(:id, nil, append_msg: I18n.t('cmdb.contract.invalid_group_id'), code: :invalid_value), bad_request_error_pattern(:category, nil, append_msg: I18n.t('validation.invalid_category'), code: :invalid_value), bad_request_error_pattern(:date_range, nil, append_msg: I18n.t('validation.invalid_date_range'), code: :invalid_value)])
    end
    it 'agents leaderboard with love category without surveys feature' do
      @account.remove_feature(:surveys) if @account.features_included?(:surveys)
      get(:agents, params: controller_params(category: 'love', date_range: 'current_month', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)[:params])
      assert_response(400)
      match_json([bad_request_error_pattern(:category, nil, append_msg: I18n.t('validation.invalid_category'), code: :invalid_value)])
    end
    it 'agents leaderboard mvp' do
      results = agents_score.paginate(page: 1)
      get(:agents, params: controller_params(category: 'mvp', date_range: 'current_month', page: '1', workspace_id: Workspace.primary_workspace_display_id)[:params])
      assert_response(200)
      agents_list = JSON.parse(response.body)['agents']
      results.each_with_index do |score, i|
        expect(agents_list[i]['id']).to(eq(score.user_id))
      end
      meta_match(JSON.parse(response.body)['meta'], results)
    end
    it 'agents leaderboard sharpshooter' do
      results = agents_score.sharpshooter.paginate(page: 1, per_page: 50)
      get(:agents, params: controller_params(category: 'sharpshooter', date_range: 'current_month', page: '1', per_page: '50', workspace_id: Workspace.primary_workspace_display_id)[:params])
      assert_response(200)
      agents_list = JSON.parse(response.body)['agents']
      results.each_with_index do |score, i|
        expect(agents_list[i]['id']).to(eq(score.user_id))
      end
      meta_match(JSON.parse(response.body)['meta'], results)
    end
    it 'agents leaderboard should return empty results if there arent any' do
      results = agents_score.speed.paginate(page: 1, per_page: 50)
      get(:agents, params: controller_params(category: 'speed', date_range: 'current_month', page: '1', per_page: '50', workspace_id: Workspace.primary_workspace_display_id)[:params])
      assert_response(200)
      agents_list = JSON.parse(response.body)['agents']
      expect([]).to(eq(agents_list))
      meta_match(JSON.parse(response.body)['meta'], results)
    end
    it 'agents leaderboard love' do
      @account.add_feature(:surveys) unless @account.features_included?(:surveys)
      results = agents_score.love.paginate(page: 1, per_page: 50)
      get(:agents, params: controller_params(category: 'love', date_range: 'current_month', page: '1', per_page: '50', workspace_id: Workspace.primary_workspace_display_id)[:params])
      assert_response(200)
      agents_list = JSON.parse(response.body)['agents']
      results.each_with_index do |score, i|
        expect(agents_list[i]['id']).to(eq(score.user_id))
      end
      meta_match(JSON.parse(response.body)['meta'], results)
    end
    it 'groups leaderboard mvp' do
      results = groups_score.paginate(page: 1, per_page: '30')
      get(:groups, params: controller_params(category: 'mvp', date_range: 'current_month', page: '1', per_page: '30', workspace_id: Workspace.primary_workspace_display_id)[:params])
      assert_response(200)
      groups_list = JSON.parse(response.body)['groups']
      results.each_with_index do |score, i|
        expect(groups_list[i]['id']).to(eq(score.group_id))
      end
      meta_match(JSON.parse(response.body)['meta'], results)
    end
    it 'groups leaderboard sharpshooter pagination check' do
      results = groups_score.sharpshooter.paginate(page: 2, per_page: 1)
      get(:groups, params: controller_params(category: 'sharpshooter', date_range: 'current_month', page: '2', per_page: '1', workspace_id: Workspace.primary_workspace_display_id)[:params])
      assert_response(200)
      groups_list = JSON.parse(response.body)['groups']
      results.each_with_index do |score, i|
        expect(groups_list[i]['id']).to(eq(score.group_id))
      end
      meta_match(JSON.parse(response.body)['meta'], results)
    end
    it 'groups leaderboard should return empty results if there arent any' do
      results = groups_score.speed.paginate(page: 1, per_page: 50)
      get(:groups, params: controller_params(category: 'speed', date_range: 'current_month', page: '1', per_page: '50', workspace_id: Workspace.primary_workspace_display_id)[:params])
      assert_response(200)
      groups_list = JSON.parse(response.body)['groups']
      expect([]).to(eq(groups_list))
      meta_match(JSON.parse(response.body)['meta'], results)
    end
    it 'groups leaderboard love' do
      @account.add_feature(:surveys) unless @account.features_included?(:surveys)
      results = groups_score.love.paginate(page: 1, per_page: 50)
      get(:groups, params: controller_params(category: 'love', date_range: 'current_month', page: '1', per_page: '50', workspace_id: Workspace.primary_workspace_display_id)[:params])
      assert_response(200)
      groups_list = JSON.parse(response.body)['groups']
      results.each_with_index do |score, i|
        expect(groups_list[i]['id']).to(eq(score.group_id))
      end
      meta_match(JSON.parse(response.body)['meta'], results)
    end
    it 'group agents mvp' do
      results = group_agents_score(@group_two).paginate(page: 1, per_page: 50)
      get(:group_agents, params: controller_params(id: @group_two.id, category: 'mvp', date_range: 'current_month', page: '1', per_page: '50', workspace_id: Workspace.primary_workspace_display_id)[:params])
      assert_response(200)
      agents_list = JSON.parse(response.body)['agents']
      results.each_with_index do |score, i|
        expect(agents_list[i]['id']).to(eq(score.user_id))
      end
      meta_match(JSON.parse(response.body)['meta'], results)
    end
  end
end
