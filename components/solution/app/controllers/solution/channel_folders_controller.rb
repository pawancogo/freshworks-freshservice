# frozen_string_literal: true

class Solution::ChannelFoldersController < Solution::FoldersV2Controller

  include Itil::ServiceAuth
	
	skip_before_action :set_time_zone, :check_day_pass_usage_with_user_time_zone, :set_msg_id
	skip_before_action :check_privilege, only: [:index, :show]
	skip_before_action :after_load_object, only: :show

	def index
    head(:forbidden) && return if params[:category_id].nil?
    load_category
    return if performed?
    # If request comes from ML service and the filter param  is 'all', then we give private folders also. Needed for article suggestion in MS teams virtual agent.
    if ml_request? && filter.eql?('all')
      load_objects(@category.folders)
    else
      # note fetching only visible to :all folders. If there is any change here, it will have impact on Solution Article Suggestor
      load_objects(@category.folders.visible(nil))
    end
    render_view(Solution::FolderBlueprint,@items,200,{view: :public_api, root: :folders})
  end

  private

  def ml_request?
    auth_header = request.headers["Authorization"]
    token = AuthHelper.check_jwt_format(auth_header) if auth_header
    return unless token
    payload = JSON.parse(jwt_decode64(token.split('.')[1]))
    payload["iss"] == "ml"
  end

  def validate_filter_params
    params.permit(:category_id, :version, :format, :k, :per_page, :page, :filter)
    folder_filter = Solution::FoldersFilterValidation.new(params, nil, true)
    render_errors(folder_filter.errors, folder_filter.error_options) unless folder_filter.valid?
  end

  def filter
    params[:filter] || 'public'
  end

end