class Itil::DepartmentsController < Admin::AdminController

  include HelpdeskControllerMethods
  include Itil::ItilHelperMethods
  include Itil::DepartmentsHelper
  include StrongParams::Department

  skip_before_action :build_item
  skip_before_action :load_item
  alias :build_department :build_item
  alias :load_department :load_item
  
  before_action :build_department_users_attributes, only: [:create, :update]
  before_action :build_department, only: [:new, :create, :add_department]
  before_action :load_department, only: [:show, :add_member, :edit, :update, :detach_user, :destroy, :department_users]
  before_action :change_params, only: [:autocomplete]
  around_action :custom_run_on_replica, only: [:index, :show, :autocomplete]
  before_action :validate_custom_date, :validate_custom_dropdown, only: [:create, :update]

  def index
    @departments = scoper.includes([:head, :prime_user]).paginate(:per_page => 10, :page => params[:page])
    respond_to do |format|
      format.html  
      format.json do 
          array = []
          @departments.includes([:department_domains]).each { |dept| 
            #Removing the root node, so that it conforms to JSON REST API standards
            array << dept.as_json['itil_department']
          }
          render :json => array
      end
    end
  end

   def show
    respond_to do |format|
      format.html
      format.json {render :json => @item.to_json}
    end
  end

  def user_departments
    respond_to do |format|
      user = params[:email].present? ? current_account.user_emails.user_for_email(params[:email]) : 
                current_account.users.find_by(id: params[:id])
      departments = []
      if (user.blank? || user.departments.blank?)
        departments = Itil::Department.get_departments(current_account).collect {|d| { id: d[0], name: d[1] }}
        departments.insert(0, {:id => "", :name => "..."})
      else
        departments = user.departments.map {|d| { :id => d.id, :name => d.name }}
      end
      format.json {render :json => departments}
    end
  end

  def add_member
    begin
      members = params[:member_id].scan(/\d+/)
      @item.add_members(members)
    rescue => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error "Error while adding the member id - #{e.message}"
    end
    respond_to do |format|
      format.html { redirect_to action: 'show' }
      format.json { render json: { success: true, item: @item }.to_json }
    end
  end

  def department_users
    respond_to do |format|
      format.html
      format.json { render json: { success:true, users: @item.users }.to_json }
    end
  end

  def detach_user
    @item.detach_user(params[:user_id])
    respond_to do |format|
      format.html { head :ok }
      format.json { render json: { success:true }.to_json }
    end
  end

  def build_department_users_attributes
     if params[:itil_department][:head_id] || params[:itil_department][:prime_user_id]
        unless params[:itil_department].has_key?(:department_users_attributes)
         
          dept_body_hash = { :department_users_attributes => {}}
          [:head_id, :prime_user_id].each {|id| dept_body_hash[:department_users_attributes][id] = params[:itil_department][id] if params[:itil_department][id]}
        
          params[:itil_department].merge!(dept_body_hash).tap do |t| 
            t.delete(:head_id) if t[:head_id]
            t.delete(:prime_user_id) if t[:prime_user_id]
          end 
        end 
      end
  end


  def add_department
    render :partial => "add_department_form", :locals => { :title => t('itil.departments.new'), :url => itil_departments_path }
  end


  def destroy
    if @department.destroy
      flash[:notice] = t('department.department_delete', department_name: @department.name)
    else
      flash[:error] = @department.errors.full_messages.join
    end
    redirect_to after_destroy_url
  end

  def export_csv
    department_title = msp_enabled? ? t('itil.departments.title_msp') : t('itil.departments.title')
    department_title.downcase!
    dept_title_singular = (department_title == 'departments') ? 'department' : 'company'
    if validate_export_params?
      portal_url = main_portal? ? current_account.host : current_portal.portal_url
      export_params = { csv_hash: params[:export_fields], current_user_id: current_user.id, portal_url: portal_url, msp_title: department_title }
      SidekiqWorker.enqueue(Itil::ExportDepartments, export_params)
      flash[:info] = t('department.export_successful', dep_title: dept_title_singular)
    else
      flash[:warning] ||= t('department.invalid_export_params', dep_title: dept_title_singular)
    end
    redirect_back(fallback_location: root_path)
  end

  def permit_cname
    nscname
  end

  def allowed_permit_action?
    [:create, :update, :detach_user, :add_member].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    super | [:member_id, :user_id, :head_id]
  end

  private

  def admin_module
    true
  end

  def mod
    :departments
  end

  def permissible(workspace_id, permissible_workspace_ids)
    return super unless [:index].include?(action)
    return permissible_workspace_ids.present? if workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    permissible_workspace_ids.include?(workspace_id)
  end

  def scoper
    current_account.departments
  end

  def nscname
    @nscname ||= "itil_department"
  end

  def after_destroy_url
    itil_departments_url
  end

  def create_error
    respond_to do |format|
      format.html { render :action => :new }
      format.xml  { render :xml => @item.errors }
      format.js   
      format.widget {
        flash[:error] = "Error in creating the ticket. Try again later."
        render :action=>:create_ticket_status, :layout => "widgets/contacts"
      }
      format.json {
        render :json => { :status => false, :errors => @item.errors }.to_json
      }
    end
  end

  def edit_error
    respond_to do |format|
      format.html { render action: :edit }
      format.xml  { render xml: @item.errors }
      format.js
      format.json { render json: { status: false, errors: @item.errors }.to_json }
    end
  end

  #overwritten for msp content change
  def post_persist
    flash[:notice] = I18n.t(:"flash.general.#{params[:action]}.success",
                            human_name: msp_enabled? ? CustomTranslate.module_name("company") : CustomTranslate.module_name("department"))
    respond_to do |format|
      format.html { redirect_to params[:redirect_to].present? ? params[:redirect_to].to_s : item_url }
      format.xml  { render :xml => @item.to_xml, :status => :created, :location => url_for(@item) }
      format.js
      format.json { 
        render :json => {:status => true,:item => @item}.to_json
      }
    end
  end

  def change_params
    params[:v] = params[:q] if params[:q].present?
  end

  def custom_run_on_replica
    if api_call? || params[:action].eql?("autocomplete")
      run_on_replica { yield }
    else
      yield
    end
  end

  def validate_export_params?
    ( params[:export_fields].values - department_export_allowed_fields.map { |cf_fld| cf_fld[:name] } ).blank?
  end

  def validate_custom_date
    return if params[:itil_department][:custom_field].blank?
    param_custom_date_fields = ((current_account.department_forms.first.custom_date_fields.map { |cf| cf.name }) & params[:itil_department][:custom_field].keys)
    return if param_custom_date_fields.blank?
    param_custom_date_fields.each { |custom_field_name| params[:itil_department][:custom_field][custom_field_name] = params[:itil_department][:custom_field][custom_field_name].to_s.split("T")[0] }
  end

  def validate_custom_dropdown
    custom_field = params.dig(:itil_department, :custom_field)
    return if custom_field.blank?
    if params.dig(:action) == "update"
      validatable_delegator_attributes = params[:itil_department].select { |key, _value| (params[:itil_department].delete(key); true) if DepartmentConstants::VALIDATABLE_DELEGATOR_ATTRIBUTES.include?(key) }
      @item.assign_attributes(validatable_delegator_attributes)
    end
    department_delegator = DepartmentDelegator.new({ custom_fields: custom_field }, @item)
    return if department_delegator.valid?
    add_errors_to_department(department_delegator)
    (params.dig(:action) == "create") ? create_error : edit_error if @item.errors.any?
  end

  def add_errors_to_department(department_delegator)
    department_form = Account.current.department_form_from_cache
    custom_dropdown_label_and_name_mapping = department_form.custom_dropdown_fields.map { |field| [field.name, field.label] }.to_h.with_indifferent_access
    custom_dropdown_field_names = custom_dropdown_label_and_name_mapping.keys
    department_delegator.errors.errors.each do |error|
      @item.errors.add(:base, "#{custom_dropdown_label_and_name_mapping[error.attribute]} #{I18n.t('company.errors.custom_dropdown')}") if custom_dropdown_field_names.include?(error.attribute.to_s) && error.type == :not_included
    end
  end
end
