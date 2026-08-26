class Itil::FormTemplatesController < ApplicationController

  include Demo::RestrictActions

  layout :page_layout, only: :index
  before_action :set_current_workspace, except: [:accessible_templates, :search_templates]
  verify_workspace_access! mod: :form_templates, except: [:accessible_templates, :search_templates]
  before_action :access_denied, unless: :has_feature_and_priv?
  skip_before_action :access_denied, only: [:accessible_templates, :search_templates]
  before_action :template_limit_reached?, only: [:new, :create, :clone_template]
  before_action :fetch_plan_attachments, only: [:create]
  before_action :reset_params_struct, only: [:create, :update]
  before_action :run_ci_validation_checks , only: [:create, :update], if: :ci_validation_required?
  include FormatDates
  include HelpdeskControllerMethods
  include SharedPersonalMethods
  include Helpdesk::AccessibleElements
  include CloudFilesHelper
  include Itil::RouteHelper
  include Support::Itam::CiValidationChecks

  skip_before_action :reset_access_type, :manage_personal_tab, :set_selected_tab

  before_action :log_and_store_cname_params, only: [:create, :update]
  before_action :construct_attachments, :assign_data, only: [:create, :update]
  before_action :assign_description, only: [:edit, :clone_template]
  before_action :set_native_mobile, only: [:accessible_templates, :search_templates]
  after_action  :clear_template_cache, only: [:create, :destroy]
  around_action :exception_handling , only: [:create, :update]

  def index
    @per_page =  ((params[:per_page].blank? || params[:per_page].to_i.zero? || params[:per_page].to_i > 15) ? 
      15 :  params[:per_page])
    @page = params[:page].to_i.zero? ? nil : params[:page]
    @all_items = scoper.order(:name).paginate(per_page: @per_page, page: @page)
  end

  def create
    if @item.save
      after_upsert("create")
    else
      @current_tab = cookies[:template_show_tab]
      default_accessible_values
      render :action => 'new'
    end
  end

  def update
    if @item.update(params[module_type])
      after_upsert("update")
    else
      @current_tab = cookies[:template_show_tab]
      render :action => 'edit'
    end
  end

  def clone_template
    @all_attachments = @item.attachments
    @cloud_files     = @item.cloud_files
    @cmdb_requests   = @item.cmdb_requests
    clone_attributes
    @item.name = "#{I18n.t('ticket_templates.copy_of')} #{@item.name}"
  end

  def accessible_templates
    recent_ids = recent_templ_ids
    if recent_ids.present?
      recent_templ_query = ["`form_templates`.id IN (?) and template_type = ? and workspace_id IN (?)", recent_ids, template_type, accessible_ws]
      recent_templ = fetch_templates(query: recent_templ_query, recent_ids: recent_ids, size: RECENT_TEMPLATES)
    else
      recent_ids   = ""
      recent_templ = []
    end
    size = ITEMS_TO_DISPLAY - recent_templ.count
    acc_templ_query = ["`form_templates`.id NOT IN (?) and template_type = ? and workspace_id IN (?)", recent_ids, template_type, accessible_ws]
    acc_templ = fetch_templates(query: acc_templ_query, size: size, excluded_ids: recent_ids)
    respond_to do |format| 
      response_data = { all_acc_templates: acc_templ, recent_templates: recent_templ }
      response_data[:workspace_id] = ( Workspace.single_workspace_mode ? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID : current_user.user_workspaces("manage_#{mod_name}_templates".to_sym).first&.display_id)
      format.json { render json: response_data }
      format.nmobile { render json: response_data }
    end
  end

  def search_templates
    search_templates_query = ["`form_templates`.name like ? and template_type = ? and workspace_id IN (?)", "%#{params[:search_string]}%", template_type, accessible_ws]
    search_acc_templ = fetch_templates(query: search_templates_query)
    respond_to do |format| 
     format.json { render :json => { :all_acc_templates => search_acc_templ } }
     format.nmobile { render :json => { :all_acc_templates => search_acc_templ } }
    end
  end

  protected

  def clear_template_cache
    clear_template_count_cache(mod_name)
  end

  def template_type
    @temp_type ||= Itil::FormTemplate::PARENT_TEMPLATES[mod_name]
  end

  def nscname
    "template_data"
  end

  def load_item
    @item = scoper.find_by(id: params[:id])
  end

  def build_item
    @item ||= scoper.new
    @item.attributes = params[module_type] || {}
  end

  def has_privilege?
    privilege?(:"manage_#{mod_name}_templates")
  end

  def allowed_permit_action?
    [:create, :update].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    [:name, :description, :template_type, :template_data, :data_description_html, accessible_attributes: {},
    cmdb_requests_attributes: {}, device42_cmdb_requests_attributes: {},
    attachments_attributes: {},
    chn_planning_templates_attributes: {}]
  end

  def permit_cname
    module_type
  end

  def module_type
    @type ||= :itil_form_template
  end

  def human_name
    "template"
  end

  def initialize_variable
    @tkt_template = @item
    @tkt_name_placeholder = (ws_template? ? "name_#{ws_template_name}" : 'name')
    @tkt_desc_placeholder = (ws_template? ? "description_#{ws_template_name}" : 'description')
  end

  def ws_template?
    !%w(it blank).include?(Workspace.current.template_type_name)
  end

  def ws_template_name
    template_name = Workspace.current.template_type_name
    if %w(all_purpose facilities).include?(template_name)
      Workspace::TEMPLATE_TYPE_BY_ID[3]
    elsif %w(hr finance).include?(template_name)
      Workspace::TEMPLATE_TYPE_BY_ID[4]
    else
      Workspace::TEMPLATE_TYPE_BY_ID[5]
    end
  end

   def redirect_url
    resource_locator('admin_form_templates', :index, module: mod_name.to_s)
  end

  def template_limit_reached?
    redirect_to(resource_locator('admin_form_templates', :index)) if templates_count_from_cache(mod_name) >= Itil::FormTemplate::TOTAL_SHARED_TEMPLATES
  end

  def reset_params_struct
    @template_data_params = params[:template_data]
    [:"#{mod_name}_body_attributes", :custom_field].each do |attrs|
      if @template_data_params.keys.include? "#{attrs}"
        attrs == :custom_field ? @template_data_params.merge!(@template_data_params[attrs]) :
          @data_descp = @template_data_params[attrs][:description_html]
        @template_data_params.delete(attrs)
      end
    end
    cb_names = get_custom_field_names(:checkbox)
    reset_check_box(@template_data_params,cb_names) if cb_names.present?
    df_names = get_custom_field_names(:date).concat(default_date_fields)
    reset_date_fields(@template_data_params,df_names) if df_names.present?
    @template_data_params.delete_if {|key, value| value.blank? }
  end

  def get_custom_field_names type
    current_account.send("#{mod_name}_fields").send("custom_#{type}_fields").map(&:name)
  end

  def reset_check_box data,cb_names
    cb_names.map do |cb_name|
      if data.keys.include?(cb_name)
        data[cb_name] = (data[cb_name] == "1") ? true : false
      end
    end
  end

  def reset_date_fields data,df_names
    df_names.each do |date|
      data[date] = parse_date(data[:"#{date}_date"], data[:"#{date}_time"]) unless data[:"#{date}_date"].blank?
      data.delete(:"#{date}_date")
      data.delete(:"#{date}_time")
    end
  end

  def construct_attachments
    fetch_item_attachments
    build_attachments @item, :template_data
    associate_attachments(@item, params)
    @template_data_params.delete(:attachments)
  end

  def assign_description
    @item.template_data[:description_html] = @item.data_description_html
  end

  def assign_data
    @item.data_description_html = @data_descp
    @item.template_data = (@template_data_params.present? ?
      @item.sanitize_template_data(@template_data_params) : @template_data_params)
  end

  def has_feature_and_priv?
    current_account.features_included?(:form_templates) && has_privilege?
  end

  def page_layout
    false
  end

  def current_tab_shared?
    "shared"
  end

  def exception_handling
    begin
      yield
    rescue ActiveRecord::RecordNotUnique => e
      flash[:error] = I18n.t("ticket_templates.errors.duplicate_title")
      render :action => params[:action].eql?("create") ? 'new' : 'edit'
    rescue => e
      NewRelic::Agent.notice_error(e,{:description => "error occured while creating templates"})
      render :action => params[:action].eql?("create") ? 'new' : 'edit'
    end
  end

  def recent_templ_ids
    if params[:recent_ids]
      recent_ids = ActiveSupport::JSON.decode(params[:recent_ids])
      recent_ids.compact!
      recent_ids
    end
  end

  def accessible_ws
    privilege = mod_name.eql?(:ticket) ? :manage_tickets : "create_#{mod_name}s".to_sym
    return @accessible_ws[privilege] if @accessible_ws&.key?(privilege)
    @accessible_ws ||= {}
    @accessible_ws[privilege] = current_user.user_workspaces(privilege).map(&:display_id)
    @accessible_ws[privilege]
  end

  def log_and_store_cname_params
    Rails.logger.info("Cname params from Form Templates controller #{params['itil_form_template']}")
    key = Redis::RedisKeys.key(:form_templates_controller_params, action_name)
    BaseRedis.sadd(key, params['itil_form_template']&.keys)
  end
end