# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Helpdesk::LeaderboardController do
	include GroupHelper
	include QuestHelper

	setup :activate_authlogic

	before_all do
		@account.support_scores.destroy_all
		@limit = 1

		# Create Agent
		@agent1 = add_test_agent(@account)
		@agent2 = add_test_agent(@account)

		# Create Group
		@group1 = create_group(@account, {name: "Group 1 Leaderboard"})
		@group2 = create_group(@account, {name: "Group 2 Leaderboard"})

		# create Quest
		quest_data = {value: "10", date: "6"}
		@soln_quest = create_article_quest(@account, quest_data)
		@tkt_quest1 = create_ticket_quest(@account, quest_data)
		@tkt_quest2 = create_ticket_quest(@account, {value: '5', date: '4'})

		# create Support_score
		create_support_score( { user_id: @agent1.id, score_trigger: Gamification::Scoreboard::Constants::SOLUTION_QUEST, score: 200,
								scorable_id: @soln_quest.id, scorable_type: "Quest" } )
		create_support_score( { user_id: @agent2.id, group_id: @group1.id, score_trigger: Gamification::Scoreboard::Constants::FIRST_CALL_RESOLUTION, score: 400,
								scorable_id: @tkt_quest1.id, scorable_type: "Helpdesk::Ticket" } )
	end

	before(:each) do
		log_in(@agent)
		@start_date = Time.zone.now.beginning_of_month
		@end_date = Time.zone.now
	end

def user_support_score
		@account.reload.support_scores.by_performance.user_score(user_scope_params).created_at_inside(@start_date, @end_date)
	end

	def group_agent_support_score
		@account.reload.support_scores.by_performance.user_score(group_agent_scope_params).created_at_inside(@start_date, @end_date)
	end

	def group_support_score
		@account.reload.support_scores.by_performance.group_score
	end

	def create_support_score(params = {})
		new_ss = FactoryBot.build( :support_score, user_id: params[:user_id],
												score_trigger: params[:score_trigger],
												group_id: params[:group_id] || nil,
												score: params[:score],
												scorable_id: params[:scorable_id],
												scorable_type: params[:scorable_type])
		new_ss.save(validate: false)
	end

	def user_scope_params
		{ conditions: ["user_id is not null"] }
	end

	def group_agent_scope_params
		{ conditions: ["support_scores.group_id = ?", @group.id] }
	end

	describe 'Ember Dashboard Enabled' do
		describe '#mini_list' do
			it 'should redirect to ember leaderboard' do
				get :mini_list
				expect(response).to redirect_to Ember::PathConstants::LEADERBOARD_PATH
			end
		end

		describe '#agents' do
			it 'should redirect to ember leaderboard' do
				get :agents
				expect(response).to redirect_to Ember::PathConstants::LEADERBOARD_PATH
			end
		end

		describe '#groups' do
			it 'should redirect to ember leaderboard' do
				get :groups
				expect(response).to redirect_to Ember::PathConstants::GROUPS_LEADERBOARD_PATH
			end
    end

		describe '#group_agents' do
			it 'should redirect to ember leaderboard' do
				get :group_agents, params: { id: @group1.id }
				expect(response).to redirect_to Ember::PathConstants::LEADERBOARD_PATH
			end
		end
	end
end
