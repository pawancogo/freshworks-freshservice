# frozen_string_literal: true

class Solution::ChannelArticlesController < Solution::ArticlesV2Controller
	
  skip_before_action :set_time_zone, :check_day_pass_usage_with_user_time_zone, :set_msg_id
  skip_before_action :check_privilege, only: [:index, :show]
	skip_before_action :check_folder_permission, only: [:show]

	def index
		head(:forbidden) && return if params[:folder_id].nil?
    load_folder
    return if performed?
    load_objects(fetch_articles)
    render_view(Solution::ArticleBlueprint, @items, 200, {view: :channel_article_index, root: :articles})
  end

  def show
    render_view(Solution::ArticleBlueprint, @item, 200, view: :public_api_show, root: :article)
  end
end