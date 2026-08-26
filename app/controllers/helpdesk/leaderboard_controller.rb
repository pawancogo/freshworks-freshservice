class Helpdesk::LeaderboardController < ApplicationController
  # To be deprecated after ember leaderboard goes live [FS-44311]
  include PathHelper
  include ReadsToSlave

  skip_before_action :check_account_restriction, only: [:mini_list]

  before_action :redirect_to_ember_groups_leaderboard, only: :groups
  before_action :redirect_to_ember_leaderboard, except: :groups
  before_action :set_selected_tab
  before_action { |c| c.requires_feature :gamification }
  before_action :check_gamification_enabled

  helper Helpdesk::LeaderboardHelper
  include Redis::RedisKeys
  include Redis::SortedSetRedis
  include Gamification::GamificationUtil

  # :nocov:
  # After ember, this code was not used in any place, so we put it here to avoid any coverage.
  def mini_list
    @mini_list_leaderboard = {}
    support_score = SupportScore.new
    current_time = Time.now.in_time_zone current_account.time_zone

    category_list.each do |category|
      response = support_score.get_leader_ids current_account, "agents", category, current_time, 1
      @mini_list_leaderboard[category] = current_account.technicians.includes(:avatar).find(response.first.first) if response
    end

    render :layout => false
  end

  def agents
    generate_leaderboard
  end

  def groups
    generate_leaderboard
  end

  def group_agents
    @group = current_account.groups.find(params[:id])
    generate_leaderboard
  end

  private

    def generate_leaderboard
      @leaderboard = {}
      support_score = SupportScore.new(:group_id => params[:id])
      group_action = params[:action] == "groups"
# commenting the part as datepicker range selection is no longer used in leaderboard
=begin
      if params[:date_range] == "select_range" && params[:date_range_selected].present?
        @date_range_val = "select_range"
        @date_range_selected = params[:date_range_selected]
        start_time = get_time(@date_range_selected.split(" - ")[0])
        end_time = get_time(@date_range_selected.split(" - ")[1]).end_of_day
        leader_module = group_action ? "group" : "user"
        action_scoper = "#{params[:action]}_scoper"
        category_list.each do |category|
          scoper = support_score.send(action_scoper, current_account, start_time, end_time)
          scoper = scoper.includes(:group) if group_action
          result = category == :mvp ? scoper.limit(50).all : scoper.send(category).limit(50).all
          @leaderboard[category] = []

          result.each do |score|
            @leaderboard[category] << [score.send(leader_module), score.tot_score]
          end
        end
      else
=end
        current_time = Time.now.in_time_zone current_account.time_zone
        module_association = group_action ? "groups" : "all_users"

        category_list.each do |category|
          leader_module_ids = support_score.get_leader_ids current_account, params[:action], category, get_months_ago_value.month.ago(current_time.end_of_month), 50
          @leaderboard[category] = []

          if leader_module_ids
            id_list = leader_module_ids.map(&:first).join(',')
            condition = {id: id_list.split(',').map(&:to_i)}
            condition = condition.merge({helpdesk_agent: 1, deleted: 0}) unless group_action
            result = current_account.send(module_association).where(condition).order(Arel.sql("FIELD(id, #{ActiveRecord::Base.send(:sanitize_sql_array, id_list)})"))
            result = result.includes(:avatar) unless group_action
            leader_module_ids.reject! {|arr| !result.map(&:id).include?(arr[0].to_i) }#removing deleted agents or grps from redis fetched value
            result.each_with_index do |leader_module, counter|
              @leaderboard[category] << [leader_module, leader_module_ids[counter][1]]
            end
          end
        # end
      end      
    end

    def get_months_ago_value
      @date_range_val = params[:date_range] && params[:date_range] != "select_range" ? params[:date_range] : "current_month"

      range_vs_months = {
        "3_months_ago" => 3,
        "2_months_ago" => 2,
        "last_month" => 1,
        "current_month" => 0
      }

      range_vs_months[@date_range_val]
    end

    def category_list
      categories = [:mvp, :sharpshooter, :speed]
      categories.insert(1, :love) if current_account.features_included?(:surveys)
      categories
    end

    # def get_time(time)
    #   Time.zone.parse(time.to_s)
    # end

    def set_selected_tab
      @selected_tab = :dashboard
    end

    def check_gamification_enabled
      if !gamification_feature?(current_account)
        render body: "Unauthorized Access", status: :unauthorized
      end
    end
  # :nocov:

  def redirect_to_ember_leaderboard
    redirect_to Ember::PathConstants::LEADERBOARD_PATH
  end

  def redirect_to_ember_groups_leaderboard
    redirect_to Ember::PathConstants::GROUPS_LEADERBOARD_PATH
  end
end
