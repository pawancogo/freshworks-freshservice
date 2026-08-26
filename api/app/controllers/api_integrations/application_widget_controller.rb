# frozen_string_literal: true
class ApiIntegrations::ApplicationWidgetController < ApiApplicationController
  include ApiIntegrations::WidgetConstants
  include Integrations::Constants
  include ApplicationWidgetHelper
  include Ticket::TicketConcern
  include Itil::Permissions

  before_action :verify_parent_access, :load_object, :set_local_integratable_id, :pre_widget_framer, only: [:widget]

  def list_apps
    acc_apps = current_account.installed_apps_hash.keys
    page_apps = WIDGET_APPS_LIST[params[:page_key]].map(&:to_sym)
    @json_response = { native_apps_list: page_apps & acc_apps}
    render_response
  end

  def widget
    begin
      frame_app_widget
      post_widget_framer
      render_response
    rescue => e
      Rails.logger.error("Error while framing widget data, App: #{@app_name}, Account: #{current_account.id}, Error: #{e.message}\n#{e.backtrace.join("\n")}")
      render_base_error(I18n.t('common.something_went_wrong'), 500)
    end
  end

  private

  def before_load_object
    validate_params
    load_widget_delegator unless performed?
  end

  def validate_params
    update_query_params if action.eql?(:widget)
    widget_validator = ApiIntegrations::ApplicationWidgetValidation.new(params)
    render_errors(widget_validator.errors, widget_validator.error_options) and return unless widget_validator.valid?
    @app_name = widget_validator.app_name
  end

  def update_query_params
    params[:module_id] = params[:module_id].to_i
    params[:item_id] = params[:item_id].to_i
  end

  def load_widget_delegator
    widget_delegator = ApiIntegrations::ApplicationWidgetDelegator.new(params)
    render_custom_errors(widget_delegator, true) and return unless widget_delegator.valid?
    @item = widget_delegator.item
  end

  def verify_parent_access
    if @item.is_a?(Helpdesk::Ticket)
      has_access = verify_ticket_permission(api_current_user, @item, false)
    else
      has_access = api_current_user.safe_send("has_#{@item.class.name.demodulize.downcase}_permission?", @item)
    end
    access_denied unless has_access
  end

  def load_object
    @installed_app ||= current_account.installed_applications.with_name(@app_name).first
    render_errors({ app_name: 'app_not_found' }) and return unless @installed_app
  end

  def set_local_integratable_id
    @local_integratable_id = []
    if TIME_SHEET_APPS.include?(@app_name)
      @local_integratable_id = Helpdesk::TimeSheet.where(workable_id: @item.id, workable_type: @item.class.name).ids
    elsif APP_NAMES[:pivotal_tracker] == @app_name
      @local_integratable_id << @item.display_id
    else
      @local_integratable_id << @item.id
    end
  end

  def pre_widget_framer
    @json_response = account_configs
    item_blueprint = MOD_BLUEPRINT_BY_ID[params[:module_id]].constantize
    @json_response.merge!(item_blueprint.render_as_hash(@item, { view: :app_widget_data, root: :item_info }))
  end

  def frame_app_widget
    view_name = (@app_name == 'office365') ? :office365_widget : :app_widget_data
    options = { view: view_name, root: :app_info, local_integratable_id: @local_integratable_id, two_way_sync_app: TWO_WAY_SYNC_APPS.include?(@app_name) }
    @json_response = @json_response.merge!(Integrations::InstalledApplicationBlueprint.render_as_hash(@installed_app, options))
  end

  def post_widget_framer
    if @app_name == 'logmein'
      logmein_hash_framer
    elsif APPS_WITH_NOTE_KEY.include?(@app_name)
      note_parser
    elsif @app_name == 'pagerduty'
      pagerduty_config_framer
    end
  end

  def render_response(status_code = 200)
    @json_response = { widget_data: @json_response }.to_json
    render '/json_response', status: status_code
  end
end
