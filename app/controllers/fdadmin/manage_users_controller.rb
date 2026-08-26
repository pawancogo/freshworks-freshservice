# frozen_string_literal: true
class Fdadmin::ManageUsersController < Fdadmin::DevopsMainController
  include ModelControllerMethods
  include AdminControllerMethods
  include Fdadmin::PaginationMethods

  before_action :set_selected_tab, :load_whitelist_user
  skip_before_action :check_admin_user_privilege

  def add_whitelisted_user_id
    result = {}
    if check_user
      item = WhitelistUser.new(user_id: params[:user_id])
      item.account_id = params[:account_id]
      if item.save
        result[:status] = 'success'
      else
        result[:status] = 'error'
      end
    else
      result[:status] = 'notice'
    end

    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def check_user
    Sharding.admin_select_shard_of(params[:account_id]) do
      User.exists?(id: params[:user_id], account_id: params[:account_id])
    end
  end

  def remove_whitelisted_user_id
    result = {}
    item = WhitelistUser.find_by(user_id: params[:user_id])
    if item.destroy
      result[:status] = 'success'
    else
      result[:status] = 'error'
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def load_whitelist_user
    @user_ids = WhitelistUser.all.map { |e| [e.user_id, e.account_id ] }
  end

  def get_whitelisted_users
    @full_list = WhitelistUser.all.map { |e| [e.user_id.to_s, e.account_id.to_s] }
    respond_to do |format|
      format.json do
        render json: paginated_response
      end
    end
  end

  def sync_admin_user
    result = {}
    attrs = { email: params[:email], name: params[:name], role: params[:role].to_i }
    email = params[:old_email].present? ? params[:old_email] : params[:email]
    user = AdminUser.find_by(email: email)
    user.present? ? user.assign_attributes(attrs) : user = AdminUser.new(attrs)
    user.active = params[:active]
    user.save(validate: false) ? result[:status] = 'success' : result[:status] = 'error'
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  protected

  def set_selected_tab
    @selected_tab = :users
  end

  def check_admin_user_privilege
    check_user_previlege(:users)
  end
end
