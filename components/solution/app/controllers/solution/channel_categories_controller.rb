# frozen_string_literal: true

class Solution::ChannelCategoriesController < Solution::CategoriesV2Controller
	skip_before_action :set_time_zone, :check_day_pass_usage_with_user_time_zone, :set_msg_id
	skip_before_action :check_privilege, only: [:index, :show]
end