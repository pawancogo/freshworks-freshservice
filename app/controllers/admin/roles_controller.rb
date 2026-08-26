class Admin::RolesController < Admin::AdminController
  
  include AvatarHelper
  include RolesCommonHelper
  include GlobalOnlyModuleValidationConcern
  include StrongParams::Role

  before_action :requires_feature
  before_action :redirect_to_esm_roles_page
  before_action :load_object, only: [ :show, :edit, :update, :destroy, :clone ]
  before_action :check_default, only: [ :update, :destroy ]
  before_action :check_users, only: :destroy
  before_action :validate_migration_status, only: [:create, :update, :destroy]

  def index
    @roles = scoper.paginate(:page => params[:page], :per_page => 30)
    @role_count_hash = Role.role_count_hash
    respond_to do |format|
      format.html { render :template => "/admin/roles/index", :locals => {:mod => mod}}
      format.any(:xml, :json) { render request.format.to_sym => @roles }
    end
  end
  
  def show
    redirect_to edit_admin_role_path(@role)
  end
  
  def new
    @role = scoper.new
  end
  
  def create
    if build_and_save
      flash[:notice] = t(:'flash.roles.create.success', :name => @role.name)
      respond_to do |format|
        format.html { redirect_to admin_roles_url }
      end
    else
      respond_to do |format|
        format.html { render :action => :new }
      end
    end
  end
  
  def edit
    # is there going to be a roles show? or edit, for default roles
  end
  
  def update
  	if @role.update(params[:role])
      flash[:notice] = t(:'flash.roles.update.success', :name => @role.name)
  		respond_to do |format|
        format.html { redirect_to admin_roles_url }
      end
  	else
  		respond_to do |format|
        format.html { render :action => :new }
      end
  	end
  end

  def clone
    new_item = @role.dup
    if @role.default?
      default_role_label = @role.name.parameterize.underscore
      new_item.name = t("roles.default_roles.#{default_role_label}")
      new_item.description = t("roles.default_roles.#{default_role_label + '_description'}")
    end
    new_item.name = "#{t('dispatch.copy_of')} #{new_item.name}"
    new_item.default = false
    @role = new_item
    respond_to do |format|
      format.html { render action: :edit }
    end
  end
  
  def destroy
    @role.destroy
		redirect_to admin_roles_path
  end

  def get_users_list
    users = []
    user_columns = "users.id, name, #{User.last_name}, #{User.freshid_user_id}".freeze
    role_users = scoper.find_by(id: params[:id]).users.where(deleted: false).distinct.select(user_columns).includes(:avatar, :roles)
    if role_users
      role_users.each do |user|
        users << { :id => user.id, :name => user.name, :role_ids => user.role_ids, :profile_img => get_profile_image(user), :profile_code => unique_code(user.name)}
      end
    end
    exclusions = users.collect{|user| user[:id]}.push(current_user.id)
    # since technicians has order by name desc for some reasons, we are doing reorder to replace that behaviour
    all_agents = current_account.technicians.select(user_columns).where(["id not in (?)", exclusions]).includes(:avatar, :roles).reorder(name: :asc, string_uc02: :asc)
    render json: {
        role_users: users,
        technicians: all_agents.collect {|user| {
              :id => user.id, :name => user.name, :role_ids => user.role_ids, :profile_img => get_profile_image(user), :profile_code => unique_code(user.name)
          }}}
  end

  def requires_feature
    render_request_error(:require_feature, 403, feature: :custom_roles) unless current_account.features.custom_roles?
    render_request_error(:require_feature, 403) if privilege_list.present? && (copilot_privilege? || migration_privilege? || insight_privilege?)
  end

  private

    def permit_cname
      :role
    end

    def copilot_privilege?
      (privilege_list & Helpdesk::Roles::CO_PILOT_ONLY_PRIVILEGES).present? && !current_account.freddy_copilot_addon?
    end

    def migration_privilege?
      (privilege_list & Helpdesk::Roles::FREDDY_MIGRATION_PRIVILEGES).present? && !current_account.freddy_migration_enterprise_addon?
    end

    def insight_privilege?
      (privilege_list & ::Helpdesk::Roles::FREDDY_INSIGHTS_PRIVILEGES).present? && !current_account.freddy_insights_feature?
    end

    def privilege_list
      @privilege_list ||= params[:role][:privilege_list]&.dup&.map(&:to_sym) if params[:role].present?
    end
     
    def get_profile_image(user)
      user.avatar_url_with_expiry(:thumb, '')
    end

    def validate_migration_status
      return true unless BaseRedis.get_key(Redis::RedisKeys::WORKSPACE_MIGRATION_STATUS % {account_id: Account.current.id})
      flash[:error] = I18n.t('common.something_went_wrong')
      redirect_to admin_roles_url
    end

    def scoper
      current_account.roles
    end

    def mod
      :agent
    end

    def load_object
      @role = scoper.find(params[:id]) 
    end

    def build_and_save
      @role = scoper.build(params[:role])
      @role.default = false
      @role.save
    end

    def check_default
      return unless @role.default?

      flash[:warning] = t(:'flash.roles.default_roles')
      redirect_to admin_roles_url
    end

    def check_users
      return unless @role.users.where(deleted: false).exists?
      flash[:warning] = t('flash.roles.delete.not_allowed')
      redirect_back(fallback_location: root_path)
    end

    def redirect_to_esm_roles_page
      respond_to do |format|
        format.html { redirect_to '/a/admin/roles' }
      end
    end
end