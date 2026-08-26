# frozen_string_literal: true
module Helpdesk::ApiLeaderboardConstants
  RANGE_IN_MONTHS_AGO = { '3_months_ago' => 3, '2_months_ago' => 2, 'last_month' => 1, 'current_month' => 0 }
  FILTER_PARAMS = %i(category date_range workspace_id)
  CATEGORIES = %w(mvp sharpshooter speed love)
  LEADERBOARD_CATEGORIES = %i(agents groups group_agents)
  LOVE_CATEGORY = 'love'
end
