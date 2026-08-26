class Itil::RequestersController < ContactsController
   include FreshreleaseConfig
  
   include Itil::ItilHelperMethods
   include Itil::RequestersHelper
   include ExportCsvUtil

   include Users::ControllerMethods
   include PaginationCommonMethods
   include WorkloadHelper

   # :string_uc05 -> User.freshid_user_id, :string_uc02 -> last_name
   MEMBERS_SELECT_ATTRS = %i[id name email string_uc05 string_uc02 time_zone work_schedule_id]
   WORKSPACE_ALLOWED_ACTIONS = [:suggest_members, :members, :filter_by_groups, :filter_by_projects].freeze

   before_action :set_selected_tab
   skip_before_action :record_not_found
   skip_before_action :build_item , only: [:new, :create]
   before_action :check_wlm_enabled?, only: [:suggest_members, :members, :filter_by_groups, :filter_by_projects]
   before_action :sanitize_department_user_params, only: [:create, :update, :create_contact, :update_contact]
   before_action :check_forgotten_user, except: [ :new, :create, :index, :show ]
   before_action :department_check, :load_work_schedules, only: [:edit, :update, :update_contact]
   before_action :load_departments, only: [:contact_email]
   before_action :set_department_field_required, only: :create
   before_action :validate_location_id, only: [:create, :update]
   before_action :load_requester_pm_license_users, if: :sync_requester_pm_license_users?
   before_action :validate_custom_date, only: [:create, :update]
   prepend_around_action :run_on_replica, only: [:suggest_members]
   skip_before_action :check_privilege, if: :requesters_workload?
   before_action :remove_non_editable_fields, only: [:create, :create_contact, :update, :update_contact], unless: -> { Account.current.old_sandbox? }

   def create
    if params[:user][:department_users_attributes]
      department_ids = params[:user][:department_users_attributes][:department_id].
                    split(",") if params[:user][:department_users_attributes][:department_id]
      portal = current_account.portals.exclude_main_portal.where(department_id: department_ids).order(:name).first
    end
    user_create_sobj = UserCreateService.new({
                         user_params: params[:user],
                         portal: portal,
                         portal_selection: current_portal_selection,
                         options: { required_fields: @user.required_fields&.dig(:fields), validatable_custom_fields: @user.validatable_custom_fields&.dig(:fields) }
                       })
    @user = user_create_sobj.call
    if @user
      flash[:notice] = update_notice
      respond_to do |format|
        format.html { redirect_to itil_requester_url(@user) }
        format.xml  { render :xml => @user, :status => :created, :location => itil_requester_url(@user) }
        format.json { render :json => @user.as_json }
        format.widget { render :action => :show, :layout => "widgets/contacts"}
        format.js
      end
    else
      @user = user_create_sobj.user
      check_email_exist
      respond_to do |format|
        format.html { render :action => :new}
        format.xml  { render :xml => @user.errors, :status => :unprocessable_entity} # bad request
        format.json { render :json =>@user.errors, :status => :unprocessable_entity} #bad request
        format.widget { render body: @user.errors["base"], layout: "widgets/contacts" }
        format.js
      end
    end
  end

  def suggest_members
    project_users = Integrations::Freshrelease::Client.new&.suggest_users(params[:q], 'owned_projects_members') if workload_and_pm_privilege?
    project_users ||= []
    project_users_ids = project_users.map { |user| user[:fs_user_id] }
    users_by_agent_groups_ids = current_account.users.my_agent_groups_members.where(["name like ? or string_uc02 like ? or email like ? or phone like ?", "%#{params[:q]}%", "%#{params[:q]}%", "%#{params[:q]}%", "%#{params[:q]}%"]).limit(PAGE_LIMIT).ids if current_user.privilege?(:manage_group_members_workload, nil, options: { check_for_any_workspace: true })
    users_by_agent_groups_ids ||= []
    ids = project_users_ids | users_by_agent_groups_ids
    users = current_account.users.where(id: ids)
                .includes(:freshid_authorization)
                .select(MEMBERS_SELECT_ATTRS).order(:name).limit(PAGE_LIMIT) if ids.present?
    users ||= []
    render_blueprint(users, :users)
  end

  def members
    ids = my_project_and_group_members_user_ids
    ids = ids & params[:ids].split(',').map(&:to_i) if params[:ids].present?
    users = current_account.users.where(id: ids).select(MEMBERS_SELECT_ATTRS).order(:name)
    users, ids = current_account.users.where(id: current_user.id).select(MEMBERS_SELECT_ATTRS), [current_user.id] if users.blank? && page <= 1 && params[:ids].blank?
    users = users.paginate(page: page, per_page: per_page, total_entries: ids.count)
    render_blueprint(users, :users, members_meta(users))
  end

  def filter_by_groups
    group_ids = params[:ids]&.split(',')
    users = current_account.users.my_agent_groups_members
    users = users.where(agent_groups: { group_id: group_ids }) if group_ids.present?
    users = users.select(MEMBERS_SELECT_ATTRS).paginate(page: page, per_page: per_page)
    render_blueprint(users, :users, members_meta(users))
  end

  def filter_by_projects
    fr_project_users_params = {
      bucket: 'owned_projects_members',
      per_page: per_page,
      page: page,
      sort: 'name',
      query_hash: [{ condition: 'project_memberships.project_id', operator: 'is_in', value: "#{params[:ids]}" }]
    }
    project_users, project_users_meta = Integrations::Freshrelease::Client.new.filter_users(fr_project_users_params).values_at(:users, :meta) if current_user.pm_access?
    project_users_meta ||= []
    project_users = project_users || []
    users_by_project = current_account.users.where(id: project_users.map { |user| user[:fs_user_id] })
                           .select(MEMBERS_SELECT_ATTRS).order(:name) if project_users.present?
    users_by_project ||= []
    render_blueprint(users_by_project, :users, project_users_meta)
  end

  def add_requester
    @user = current_account.users.new
    @user.user_emails.build({:primary_role => true})
    render :partial => "itil/requesters/add_requester_form"
  end

  def agent_autocomplete
    items = current_account.technicians.where(["name like ? or email like ? or phone like ?", "%#{params[:q]}%", "%#{params[:q]}%","%#{params[:q]}%"]).limit(1000)

    r = {:results => items.map {|i| {:details => i.name_details, :user_id => i.id, :value => i.name}}}
    r[:results].push({:id => current_account.kbase_email, :value => ""}) if params[:q] =~ /(kb[ase]?.*)/

    respond_to do |format|
      format.json { render :json => r.to_json }
    end
  end

  #overwritten only to modify flash[:notice]. Should remove once merge is stopped completely
  def export_csv
    portal_url = main_portal? ? current_account.host : current_portal.portal_url
    unless validate_export_params?
      flash[:warning] ||= t('flash.customers.invalid_export_params')
      redirect_to itil_requesters_path
      return
    end
    export_params = {csv_hash: params[:export_fields], user: current_user.id, portal_url: portal_url, all_contacts: params[:all_contacts]&.to_bool, client_ip: Thread.current[:client_ip] }
    SidekiqWorker.enqueue(ExportContact, export_params)
    flash[:info] = msp_content_change(:'contacts.export_start')
    redirect_back(fallback_location: root_path)
  end

  def update_password
    if params[:user][:password] != params[:user][:password_confirmation]
      flash[:error] = t(:'flash.password_resets.update.password_does_not_match')
      redirect_to change_password_itil_requester_path(@user)
    else
      @user.password = params[:user][:password]
      @user.password_confirmation = params[:user][:password_confirmation]
      @user.active = true #by Shan need to revisit..
      # FID Refactoring check do we need to handle this
      if @user.save
        @user.reset_perishable_token!
        flash[:notice] = t(:'flash.password_resets.update.success')
        redirect_to itil_requester_path(@user)
      else
        flash[:error] = @user.errors.full_messages.join("<br/>").html_safe
        redirect_to change_password_itil_requester_path(@user)
      end     
    end
    
  end


  def forget
    if @user.forget
      flash[:info] = I18n.t("user.privacy.forget_flash")
      redirect_to itil_requesters_path
      return
    end

    flash[:warning] = I18n.t('user.privacy.forget_failed')
    check_for_password_policy_error
    redirect_back(fallback_location: root_path)
  end

  def toggle_opt_out_of_analytics
    if @user.toggle_opt_out_of_analytics
      if @user.analytics_disabled?
        flash[:notice] = I18n.t("user.privacy.opt_out_of_analytics_flash")
      else
        flash[:notice] = I18n.t("user.privacy.opt_in_for_analytics_flash")
      end
      redirect_to itil_requester_path(@user)
      return
    end

    flash[:warning] = I18n.t('user.privacy.opt_out_of_analytics_failed')
    check_for_password_policy_error
    redirect_back(fallback_location: root_path)
  end

  def destroy
    users_hash = { action: 'deactivation', success: [], failure: [], alias_taken_failure: [] }
    @users.each do|user|
      user.deactivate_contact! ? (users_hash[:success] << user) : (users_hash[:failure] << user)
    end
    options = params[:basic].blank? ? { basic: true } : params[:basic].to_s.eql?("true") ? { basic: true } : {}
    respond_to do|format|
      format.html do
        flash[:notice] = render_to_string(partial: 'contacts_flash_notice', contacts: @users, locals: { users_list: users_hash }).html_safe
        redirect_to after_destroy_url
      end
      format.nmobile { render json: { success: true } }
      format.xml { render xml: @users.to_xml(options) }
      format.json { render json: :deleted }
      format.js do
        flash[:notice] = render_to_string(partial: 'contacts_flash_notice', contacts: @users, locals: { users_list: users_hash }).html_safe
        after_destroy_js
      end
    end
  end

  def restore
    users_hash = restore_users(@users, current_portal)
    # Map the user ids back to user objects from @users
    users_hash[:success] = @users.select { |user| users_hash[:success].include?(user.id) }
    users_hash[:failure] = @users.select { |user| users_hash[:failure].include?(user.id) }
    options = params[:basic].blank? ? { basic: true } : params[:basic].to_s.eql?("true") ? { basic: true } : {}
    respond_to do |format|
      format.html do
        flash[:notice] = render_to_string(partial: 'contacts_flash_notice', contacts: @users, locals: { users_list: users_hash }).html_safe
        redirect_to after_restore_url
      end
      format.nmobile { render json: { success: true } }
      format.xml { render xml: @users.to_xml(options) }
      format.json { render json: @users.to_json(options) }
      format.js do
        flash[:notice] = render_to_string(partial: 'contacts_flash_notice', contacts: @users, locals: { users_list: users_hash }).html_safe
      end
    end
  end

  protected

  def my_project_and_group_members_user_ids
    my_project_users_ids = Integrations::Freshrelease::Client.new&.my_projects_members_ids(params[:ids]) if workload_and_pm_privilege?
    my_project_users_ids ||= []
    my_group_users_ids = current_account.users.my_agent_groups_members.ids if current_user.privilege?(:manage_group_members_workload, nil, options: { check_for_any_workspace: true })
    my_group_users_ids ||= []
    my_project_users_ids | my_group_users_ids
  end

  def check_forgotten_user
    raise BadRequestException.new(fallback_location: itil_requesters_path) if @user && @user.forgotten?
  end
    
  def set_selected_tab
      @selected_tab = :admin
  end

  def check_for_password_policy_error
    if @user.errors.any? && @user.errors.full_messages.detect{|s| s.include?("Password")}
       flash[:notice] << ": #{t(:'reset_password_for_agent')}"
    end
  end

  def department_check
    @departments_as_head = @user.departments_as_head.ids
  end

  def redirection_url
    itil_requesters_url
  end

  def after_restore_url
    return itil_requester_url(@items.first) if @items.size == 1
    return itil_requesters_url
  end

  def after_destroy_url
    itil_requesters_path
  end

  def load_departments
    @departments = current_account.departments.includes([:head, :prime_user])
  end

  def permissible(workspace_id, permissible_workspace_ids)
    return super unless WORKSPACE_ALLOWED_ACTIONS.include?(action)
    return permissible_workspace_ids.present? if workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    permissible_workspace_ids.include?(workspace_id)
  end

  private

  def check_privilege
    return super unless action == :hover_card
    current_user.privilege?(:view_contacts)
  end

  def load_work_schedules
    @work_schedules = current_account.work_schedules
  end

  def sanitize_department_user_params
    return unless params[:user].key?(:department_users_attributes)
    department_params = params[:user][:department_users_attributes]
    valid_department = ParamsHelper.hash_like?(department_params) && department_params.dig(:department_id).is_a?(String)
    params[:user].delete(:department_users_attributes) unless valid_department
  end

  def set_department_field_required
    @user ||= scoper.new
    @user.required_fields = { fields: get_mandatory_requester_field("department"), error_label: :label }
  end

  def validate_location_id
    location_id = params[:user][:location_id]
    return unless location_id && current_account.cmdb_locations.find_by(id: location_id).nil?
    render_error("There is no location which corresponds to this ID: #{location_id}", 'bad_request' )
  end

  def validate_export_params?
    return true if Account.current.old_sandbox?
    ( params[:export_fields].values - export_customer_fields('contact').map { |cf_fld| cf_fld[:value] } ).blank?
  end

  def validate_custom_date
    return unless params[:user][:custom_field].present?
    param_custom_date_fields = ((current_account.contact_form.all_custom_date_contact_fields.map { |cf| cf.name }) & params[:user][:custom_field].keys)
    return if param_custom_date_fields.blank?
    param_custom_date_fields.each { |custom_field| params[:user][:custom_field][custom_field] = params[:user][:custom_field][custom_field].to_s.split("T")[0] }
  end

  def render_error(error_message , status)
    error = { errors: { message: error_message } }
    respond_to do |format|
      format.html do
        flash[:notice] = error_message
        return redirect_back(fallback_location: root_path) if request.env["HTTP_REFERER"].present?
        redirect_to(@user.present? ? itil_requester_path(@user) : itil_requesters_path)
      end
      format.any(:xml, :json) { render request.format.to_sym => error, :status => status.to_sym }
      format.nmobile { render json: { error: true, message: error_message }.to_json }
    end
  end

   def sync_requester_pm_license_users?
     !BaseRedis.key_exists?("#{requester_pm_license_users_redis_key}:SYNC")
   end

   # will only be called when redis storage needs sync.
   def load_requester_pm_license_users
     user_list = []
     BaseRedis.remove_key(requester_pm_license_users_redis_key) # reset all data
     return unless current_account.features_included?(:fr_project) && current_account.subscription.requester_pm_total_licenses.to_i != 0
     current_account.contacts.find_each do |requester|
       user_list << requester.id if requester.using_requester_pm_license?
     end
     BaseRedis.set_key("#{requester_pm_license_users_redis_key}:SYNC", false)
     BaseRedis.sadd(requester_pm_license_users_redis_key, user_list) unless user_list.empty?
   end

  def render_blueprint(item, root, meta = nil, status = 200, location = nil)
    item = item.includes(:work_schedule) if item.present?
    users = JSON.parse(UserBlueprint.render(item, view: :people_filter, root: root))
    users[:meta] = meta if meta.present?
    @json_response = users.to_json
    render json: @json_response, status: status, location: location
  end

  def members_meta(users)
    { total_pages: users.total_pages, total: users.total_entries, page: users.current_page }
  end

  def check_wlm_enabled?
    render json: { access_denied: true }, status: :forbidden unless Account.current.workload_management_enabled?
  end

  def remove_non_editable_fields
    non_editable_field_names = User.current.non_editable_contact_field_names
    params[:user][:custom_field].extract! *non_editable_field_names if params[:user][:custom_field]
    params[:user].extract! *non_editable_field_names
  end
end
