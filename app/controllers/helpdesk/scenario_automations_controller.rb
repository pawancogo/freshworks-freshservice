class Helpdesk::ScenarioAutomationsController < ApplicationController

  before_action :set_current_workspace, :check_user_workspace

  include Demo::RestrictActions
  include AutomationControllerMethods
  include SharedPersonalMethods
  include Itil::RouteHelper
  include EsmAuthorization
  include RestrictPlaceholdersMethods

  before_action :escape_html_entities_in_json
  before_action :load_config, only: [:new, :edit, :clone]
  before_action :set_type, only: :new
  before_action :check_automation_feature
  before_action :validate_restricted_placeholders, only: [:create, :update], unless: -> { Account.current.old_sandbox? }

  def create
    @item.action_data = params[:action_data].blank? ? [] : (ActiveSupport::JSON.decode params[:action_data])
    @item.match_type ||= :all
    set_task_params @item.action_data if @item.action_data
    set_nested_fields_data @item.action_data if @item.action_data
    set_task_custom_fields @item.action_data
    if @item.save
      after_upsert("create")
    else
      @current_tab = cookies[:scenario_show_tab]
      default_accessible_values
      load_config
      edit_info
      render :action => 'new'
    end
  end

  def update
    @item.action_data = params[:action_data].blank? ? [] : (ActiveSupport::JSON.decode params[:action_data])
    set_task_params @item.action_data
    set_nested_fields_data @item.action_data
    set_task_custom_fields @item.action_data
    if @item.update(params[:va_rule])
      after_upsert("update")
    else
      @current_tab = cookies[:scenario_show_tab]
      load_config
      edit_info
      render :action => 'edit'
    end
  end

  def edit
    edit_info
  end

  def clone
    edit_info
    clone_attributes
    @item.name = "#{I18n.t('dispatch.copy_of')} #{@item.name}"
  end

  protected

  def scoper
    Workspace.current.scn_automations
  end

  def cname
    @cname ||= "scenario_automations"
  end

  def build_item #Some bug with build during new, so moved here from ModelControllerMethods
    @item = params[:va_rule].nil? ? ScenarioAutomation.new : scoper.build(params[:va_rule])
    @item.position = scoper.maximum(:position).to_i + 1 if params[:va_rule].present?
  end

  def human_name
    "scenario"
  end

  def check_automation_feature
    requires_feature :scenario_automations
  end

  def has_privilege?
    privilege?(:manage_scenario_automation_rules)
  end

  def module_type
    @type ||= :va_rule
  end

  def initialize_variable
    @va_rule = @item
  end

  def redirect_url
    url_generator( "/admin/scenario_automations/tab/#{@current_tab}")
  end

  def set_type
    @item.match_type = :all
  end

  def edit_info
    edit_data @item
  end

  def load_item
    super
    @va_rule = @item
  end

  def check_user_workspace
    access_denied if @current_workspace.nil? || !esm_allowed? || Workspace.current.global_workspace?
  end

  private

  def allowed_permit_action?
    [:create, :update].include?(action_name.to_sym)
  end
  def accessible_permit_keys
    [:name, :description, :action_data, accessible_attributes: [:access_type, group_ids: []]]
  end
  def permit_cname
    :va_rule
  end

  def validate_restricted_placeholders
    return if params[:action_data].blank?
    action_data = params[:action_data]
    placeholder_validation = validate_placeholders(action_data)
    return unless placeholder_validation
    flash[:error] = t('admin.workflow.restricted_fields_present', restricted_fields: placeholder_validation)
    redirect_back(fallback_location: root_path)
  end
end
