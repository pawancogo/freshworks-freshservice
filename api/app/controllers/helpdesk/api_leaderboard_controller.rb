# frozen_string_literal: true
class Helpdesk::ApiLeaderboardController < ApiApplicationController
  include Helpdesk::ApiLeaderboardConstants
  include ApiLeaderboardHelper
  include ReadsToSlave

  skip_before_action :load_object
  before_action :validate_filter_params, only: LEADERBOARD_CATEGORIES

  LEADERBOARD_CATEGORIES.each do |method_name|
    define_method method_name do
      generate_leaderboard(method_name)
    end
  end

  private

  def generate_leaderboard(board_category)
    current_time = Time.now.in_time_zone(current_account.time_zone)
    leader_module = get_leaders(board_category, params[:category].to_sym, months_ago_range.month.ago(current_time).end_of_month)
    render_view(SupportScoreBlueprint, leader_module, 200, view: leaderboard_view, root: leaderboard_root_key, meta: ListMetaBuilder.new(leader_module))
  end

  def months_ago_range
    RANGE_IN_MONTHS_AGO[params[:date_range]]
  end

  def leaderboard_view
    group_action? ? :groups_leaderboard : :agents_leaderboard
  end

  def leaderboard_root_key
    group_action? ? :groups : :agents
  end

  def group_action?
    action.eql?(:groups)
  end

  def feature_name
    Gamification::GamificationUtil::GAMIFICATION_FEATURES
  end

  def validate_filter_params
    params.permit(*ApiConstants::DEFAULT_PARAMS, *ApiConstants::PAGINATE_FIELDS, *FILTER_PARAMS)
    leaderboard = Helpdesk::ApiLeaderboardValidation.new(params, nil, true)
    render_custom_errors(leaderboard, true) unless leaderboard.valid?(action)
  end

  def admin_module
    true
  end
end
