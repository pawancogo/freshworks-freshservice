class Admin::BusinessCalendarsController <  Admin::AdminController
  include Helpdesk::ReorderUtility
  include BusinessRules::FilterComponentHelper
  include Itil::RouteHelper
  include BusinessCalendarHelper

  verify_workspace_access! mod: :business_calendar
  before_action { |c| c.requires_feature :business_hours }
  before_action(only: [:create, :destroy]) do |c|
    c.requires_feature :multiple_business_hours
  end
  before_action :load_object, only: [:update, :destroy, :edit]
  before_action only: [:update], unless: -> { feature?(:multiple_business_hours) || @item.id == current_account.business_calendar.default.first.id } do
    redirect_back_or_default action: 'index'
  end
  before_action :check_bh_limit?, only: :create
  before_action :sanitize_params, only: [:create, :update]
  before_action :initialize_mod, only: [:filter_component_source_data]

  META_FIELDS = %w(department_id email)

  def load_object
    @business_calendar = scoper.find_by(id: params[:id])
    @item = @business_calendar # used in filter component helper
    render_404 unless @item
  end
   
  def index
    if feature?(:multiple_business_hours)
      business_hours = Workspace.current.business_calendar
      @business_calendars = business_hours.order_by_position
      respond_to do |format|
        format.html # index.html.erb
        format.xml  { render :xml => @business_calendars }
      end
    else
      redirect_to_edit_action
    end
    
  end

  def new
    if feature?(:multiple_business_hours)
      @business_calendar = Workspace.current.ws_business_calendars.new
      respond_to do |format|
        format.html # new.html.erb
        format.xml  { render :xml => @business_calendar }
      end
    else
      redirect_to :action => 'edit', :id => current_account.business_calendar.default.first.id
    end
  end

  def create
    process_data
    @business_calendar = scoper.new(business_time_data: @business_time, holiday_data: @holiday_data,
                          name: @name, description: @description, time_zone: @time_zone, condition_data: @condition_data )

    @business_calendar.account_id = current_account.id
    @business_calendar.position = scoper.maximum(:position).to_i + 1
    if @business_calendar.save
      flash[:notice] = t(:'flash.business_hours.create.success')
    else
      flash[:notice] = t(:'flash.business_hours.create.failure')
    end
    update_added_users if Account.current.workload_management_enabled?
    redirect_back_or_default :action => 'index'
  end

  def edit
      load_meta_data
      respond_to do |format|
      format.html # edit.html.erb
      format.xml  { render :xml => @business_calendar }
    end
  end
 
  def update
    process_data

    status = @business_calendar.update(business_time_data: @business_time, holiday_data: @holiday_data,
                                                name: @name, description: @description, time_zone: @time_zone, condition_data: @condition_data )
    update_added_users if Account.current.workload_management_enabled?
    update_removed_user if Account.current.workload_management_enabled?
    if request.xhr?
      render json: {status: status}
    else
      if status 
        flash[:notice] = t(:'flash.business_hours.update.success')
      else
        flash[:notice] = t(:'flash.business_hours.update.failure')
      end
      redirect_back_or_default :action => 'index'
    end
  end

  def destroy
    if @business_calendar.is_default?
      flash[:notice] = t(:'flash.general.destroy.failure', :human_name => I18n.t('admin.business_calendar.human_name'))
        redirect_to(:action => 'index') and return
    else
      updated_name = "#{@business_calendar.name} #{Time.zone.now.to_s}"
      @business_calendar.update(name: updated_name, deleted: true)
    end
    
    respond_to do |format|
      format.html { 
        flash[:notice] = t(:'flash.general.destroy.success', :human_name => I18n.t('admin.business_calendar.human_name'))
        redirect_to(:action => 'index') and return }
      format.xml  { head :ok }
      format.json { head :ok }
    end
  end

  def holidays
    calendar_id = params["calendar_id"]
    google_service_obj = IntegrationServices::Services::GoogleService.new(nil, {"calendar_id" => calendar_id }, user_agent: request.user_agent)
    service_response = google_service_obj.receive('list_holidays')
    if service_response[:error].blank?
      render json: service_response[:holidays].to_json
    else
      head :ok, status: HTTP::Status::BAD_REQUEST
    end
  end

  private

  def redirect_to_edit_action
    workspace_id = current_account.multi_workspace_mode? ? Workspace::GLOBAL_WORKSPACE_DISPLAY_ID : Workspace.current.display_id
    redirect_to action: 'edit', id: current_account.business_calendar.default.first.id, workspace_id: workspace_id
  end

    def sanitize_params
      params['business_calenders']['description'] = CGI.unescapeHTML(RailsFullSanitizer.sanitize params['business_calenders']['description'])
      params['business_calenders']['name'] = CGI.unescapeHTML(RailsFullSanitizer.sanitize params['business_calenders']['name'] )
      return params unless params.dig('business_calenders', 'condition_data').present?
      cond_data = JSON.parse(params['business_calenders']['condition_data'])
      cond_data.each_key do |_match_type, cond_key|
        cond_key.each do |arr_ele|
          arr_ele["value"] = CGI.unescapeHTML(RailsFullSanitizer.sanitize(arr_ele["value"])) if arr_ele.dig("value").present? && arr_ele.dig("value").class.eql?(String)
        end
      end
      params['business_calenders']['condition_data'] = cond_data.to_json
    end

    def scoper
      scope_name = (action != :index) ? 'ws_business_calendars' : 'business_calendar'
      Workspace.current.safe_send(scope_name)
    end

    def reorder_scoper
      scoper
    end

    def reorder_redirect_url
      resource_locator('admin_business_calendars', :index)
    end

    def nscname
      @nscname ||= 'business_calenders'
    end

    def allowed_permit_action?
      [:create, :update].include?(action_name.to_sym)
    end

    def accessible_permit_keys
      [:name, :description, :time_zone, :fullweek, :weekdays, :holiday_data, :condition_data]
    end

    def process_data
      @holiday_data = ActiveSupport::JSON.decode params[:business_calenders][:holiday_data]
      weekdays = ActiveSupport::JSON.decode params[:business_calenders][:weekdays]
      working_hours = params[:business_time_data]["working_hours"]
      @time_zone = params[:business_calenders][:time_zone] || current_account.time_zone
      @condition_data = params[:business_calenders][:condition_data] if params[:business_calenders][:condition_data]
      @name = params[:business_calenders]["name"] if params[:business_calenders]
      @description = params[:business_calenders]["description"] if params[:business_calenders]
      @business_time = Hash.new
      @business_time[:weekdays] = weekdays.map {|i| i.to_i}
      @business_time[:working_hours] = Hash.new
        
      @business_time[:weekdays].each do |n|
        @business_time[:working_hours][n] = normalize_end_time_of_day(working_hours, n)
      end

      @business_time[:fullweek] = "true".eql?(params[:business_calenders][:fullweek])
      
      if @business_time[:fullweek]
        @business_time[:weekdays] = [0, 1, 2, 3, 4, 5, 6]

        @business_time[:weekdays].each do |n|
          @business_time[:working_hours][n] = Hash.new
          @business_time[:working_hours][n][:beginning_of_workday] = "00:00:00 am"
          @business_time[:working_hours][n][:end_of_workday] = "11:59:59 pm"
        end
      end 
    end

    def filter_comp_fields
      Workspace.current.active_ticket_fields_from_cache.reject { |field| field.name.in?(BLACKLISTED_CONDITIONS) }
    end

    def initialize_mod
      @modules = params[:modules]
      @label_hash = {}
      @modules.each do |mod|
        @label_hash[mod] = I18n.t("itil.field_template.#{mod}_fields")
      end
      @top_level_catalog_choices = current_account.service_catalog_enabled?
      @v1_api = true
    end

    def check_bh_limit?
      return if scoper.count <= BusinessCalendarConstants::MAX_BH_LIMIT # local ws' business calendar is considered here
      flash[:notice] = I18n.t('maximum_limit_msg', mod: 'Business Hours')
      redirect_back(fallback_location: root_path)
    end

    def update_added_users
      return if params[:business_calenders][:added_users].blank?
      current_account.all_users.update_all_in_batches({ business_calendar_id: @business_calendar.id }, { id: params[:business_calenders][:added_users].split(',') })
      MemcacheKeys.delete_from_cache(MemcacheKeys.key(:agents, current_account.id))
      Workspace.all.find_each { |workspace| workspace.clear_workspace_agents_from_cache }
    end

    def update_removed_user
      return if params[:business_calenders][:removed_users].blank?
      current_account.users.update_all_in_batches({ business_calendar_id: Account.current.default_business_calendar.id }, { id: params[:business_calenders][:removed_users].split(',') })
      MemcacheKeys.delete_from_cache(MemcacheKeys.key(:agents, current_account.id))
      Workspace.all.find_each { |workspace| workspace.clear_workspace_agents_from_cache }
    end
end
