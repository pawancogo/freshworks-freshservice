class Itil::ReleasesController < ApplicationController

  include ActionView::Helpers::TextHelper
  include HelpdeskControllerMethods
  include Itil::ItilControllerMethods
  include Itil::ReleaseConstants
  include Itil::RedisKeys
  include Redis::TicketsRedis
  include Itil::Search::ItilSearch
  include Itil::ItilFilterControllerMethods
  include Itil::Permissions
  include Cmdb::AssetPermissionsConcern
    helper Release::ReleasesHelper
  helper AutocompleteHelper
  helper Itil::ItTasksHelper
  include FormatDates
  include StrongParams::Itil

  before_action :redirect_to_ember_url, only: [:index, :show, :new], if: [:web_request?, -> { request.get? }], unless: [:api_call?, :is_native_mobile?]

  skip_before_action :load_itil_item, :load_itil_items, raise: false
  skip_before_action :build_item
  alias :load_release :load_itil_item
  alias :build_release :build_item

  before_action { |c| c.requires_feature :itil_modules }
  
  before_action :set_selected_tab
  before_action :accessible_workspace, only: [:create, :update, :apply_workspace, :move_workspace]
  before_action :build_release, only: [:create , :new_release, :apply_workspace]

  before_action :load_release, only: [:show, :edit, :update, :quick_assign, :view_tab, :close, :show_close_form,
                                         :load_detach, :link_change, :unlink_change, :attach_ci, :release_summary, :completed_check, :detach_ci]
  before_action :verify_assoc_permission, only: [:link_change]
  before_action :verify_dissoc_permission, only: [:unlink_change]
  before_action :filter_edit_privileged_param_ids, only: [:assign, :pick_releases, :move_workspace]
  before_action :filter_delete_privileged_param_ids, only: [:destroy, :restore]
  before_action :load_notes, only: [:view_tab], if: :notes_tab?
  before_action :set_task_parent_mod, only: [:view_tab], if: :tasks_tab?
  before_action :set_requester, only: [:create]
  before_action :verfiy_access_permission, only: [:list_changes]

  def index
    releases = permissible_releases
    @items = releases.filter_records(params: params, filter: 'Itil::Filters::CustomReleaseFilter')
    if card_view? && flash[:bulk_failed_items_hash].present?
      @failed_item_hash = []
      flash[:bulk_failed_items_hash].each do |error_name,item_ids|
        failed_hash = { error_heading: t("js_translations.error_heading.#{error_name}"), 
          failed_items: fetch_failed_items(item_ids,releases,:itil_status) }
        @failed_item_hash.push(failed_hash) if failed_hash[:failed_items].present?
      end
    end
    respond_to do |format|
      format.html do
        set_filter_and_view(releases)
      end
      format.js do
        set_filter_and_view(releases)
      end
      format.json do
          array = []
          @items.preload(:release_body, :attachments, :notes, :group, :custom_field).each { |release| 
            #Removing the root node, so that it conforms to JSON REST API standards
            array << release.as_json['itil_release']
          }
          render :json => array
      end
    end
  end

  def new
    @item = scoper.new
    @item.workspace_id = Workspace.mode_based_workspace_id
    @item.build_release_body
  end

  def quick_assign
    if allowed_quick_assign_fields.include?(params[:assign])
      unless params[:assign] == 'agent'
        @item.send( params[:assign] + '=' ,  params[:value]) #need to change this
     #   @item[params[:assign].to_sym] = params[:value]
      else
        @item.owner = nil
        @item.owner = current_account.users.find(params[:value]) unless params[:value]== "-"
      end
      @item.save
      render :json => {:success => true}.to_json
    else
      render :json => {:success => false}.to_json
    end
  end


  def pick_releases
    failed_items = assign_itil_items current_user
    return render json: { errors: assign_multiple_error_response(failed_items) } if params[:wlm]
    respond_to do |format|
      format.html{ 
        set_failed_items_flash(@items.length, "failed_pick_items", { unprivileged_tickets: @unprivileged_ids || [], invalid_agent_group_items: failed_items })
        redirect_back(fallback_location: root_url)
      }
      format.json { render :json=>@items.to_json }
    end  
  end

  #This Method is not used AnyWhere
  def get_updated_release_count
      pluralize(@items.length, t('itil.release.flash.release_was'), t('itil.release.flash.releases_were'))
  end

  def assign
    user = params[:owner_id] ? current_account.technicians.find(params[:owner_id]) : current_user
    failed_items = assign_itil_items(user)
    return render json: { errors: assign_multiple_error_response(failed_items) } if params[:wlm]
    respond_to do |format|
      format.html {
        set_failed_items_flash(@items.length, "failed_items_assign", { unprivileged_tickets: @unprivileged_ids || [], invalid_agent_group_items: failed_items }, user)
        if user === current_user && @items.size == 1
          failed_items.present? ? (redirect_back(fallback_location: root_url)) : (redirect_to itil_release_path(@items.first))
        else
          redirect_back(fallback_location: root_url)
        end
      }
      format.json { render :json => @items.to_json }
    end
  end

  def new_release
    @linked_item = current_account.itil_changes.find_by(display_id: params[:id])
    @item.subject = @linked_item.subject
    @item.build_release_body(:description_html => "<br />#{@linked_item.description_html}")
    @item.workspace_id = @linked_item.workspace_id
    render :partial => "new_release", :locals => { :redirect_to => params[:redirect_to] }
  end

  def close
    if @item.update(params[:itil_release])
      flash[:notice] = render_to_string(:partial => '/itil/releases/close_notice')
    else
      flash[:notice] = @item.errors.full_messages.to_sentence
    end
    redirect_to item_url
  end

  def show_close_form
    render :partial => "close_form"
  end

  def view_tab
   show_content
  end

  def list_changes
    @items = permissible_changes.visible.changes_for_release.includes(:itil_module_status).all
    render :partial => "itil/shared/link_module", :locals => { :mod => "change", :items => @items, :filter_string => "changes_for_release",
              :destination => link_change_itil_release_path(:id => params[:id]), :multiple => true }
  end

  def link_change
    current_account.itil_changes.find(params[:itil_item]).each { |item|
                                    item.update("release_id" => @item.id) }
    redirect_to itil_release_path :anchor => "associations"
  end

  def unlink_change
    current_account.itil_changes.find(params[:module_id]).update(:release_id => nil)
    redirect_to itil_release_path :anchor => "associations"
  end

  def load_detach
    @item = current_account.itil_changes.find_by(display_id: params[:module_id])
    render :partial => "itil/shared/detach_module", :locals => { :destination => unlink_change_itil_release_path(:id => params[:id]), :item => @item }
  end


  def attach_ci
    @item.update(params[:itil_release])
    respond_to do |format|
      format.js{ render(partial: "itil/shared/attach_ci", locals: {item: @item.reload})}
    end
  end

  def release_summary
    render :partial => "itil/shared/update_itil_modules", :locals => {:mod => "release"}
  end

  def completed_check
    render partial: 'itil/releases/completed', locals: {item: @item}
  end

  def apply_workspace
    associate_attachments(@item, params)
    build_attachments(@item, nscname)
    @item.build_custom_field if @item.custom_field.nil?
    @item.build_release_body if @item.release_body.nil?
    @item.planned_start_date = parse_date(params[nscname][:planned_start_date_date], params[nscname][:planned_start_date_time])
    @item.planned_end_date = parse_date(params[nscname][:planned_end_date_date], params[nscname][:planned_end_date_time])
    @all_attachments = @item.attachments
    @cmdb_requests = @item.cmdb_requests
    @cloud_files = @item.cloud_files
    respond_to do |format|
      format.js do
        locals_param = { partial_locals: { association_page: params.key?(:change_id) && params.key?(:redirect_to), show_header: !(params.key?(:change_id) && params.key?(:redirect_to)) } }
        locals_param[:partial_locals].merge!({ change_id: params[:change_id], redirect_url: params[:redirect_to] }) if params.key?(:change_id) && params.key?(:redirect_to)
        render partial: '/itil/releases/apply_workspace', locals: locals_param
      end
    end
  end

private

  def set_selected_tab
    @selected_tab = :releases
  end

  #This Method is not used AnyWhere
  def set_total_entries(page, per_page)
    @items.total_entries = (per_page.to_f*(page.to_f-1))+@items.length if @items.length != per_page.to_i
  end

  def scoper
    eval "Itil::#{cname.classify}"
  end

  def allowed_quick_assign_fields
      ['agent','status','priority']
  end

  def set_filter_and_view(releases)
    @filters_options = scoper_user_filters.map { |i| {:id => i[:id], :name => i[:name], :default => false, :user_id => i.accessible.user_id} }
    @current_options = @common_filter.query_hash.map{|i|{ i["condition"] => i["value"] }}.inject({}){|h, e|h.merge! e}
    unless pjax_request?
      filter_order = DEFAULT_COLUMNS_FILTER_ORDER
      filter_order = DEFAULT_COLUMNS_FILTER_ORDER_ESM if Workspace.multi_workspace_mode?
      workspace_id = @current_options['workspace_id'] || Workspace.mode_based_workspace_id
      @curr_workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id.to_i]
      @show_options = show_options(filter_order,
        Itil::ReleaseConstants::DEFAULT_COLUMNS_FILTER_KEYS_BY_TOKEN, Itil::ReleaseConstants::DEFAULT_COLUMNS_FILTER_OPTIONS)
    end
    @current_view = @common_filter.id || @common_filter.name
    @is_default_filter = (!is_num?(view_context.current_filter))
  end

  def set_requester
    @item.requester = current_user
  end

  def process_item
    update_release if params[:change_id].present?
  end

  def update_release
    change = current_account.itil_changes.find_by(display_id: params[:change_id])
    change.update(release_id: @item.id)
  end

  def after_destroy_url
    itil_releases_url
  end

  def redis_key
    session_id = session[:session_id]
    ITIL_RELEASE_FILTERS % { account_id: current_account.id, user_id: current_user.id, session_id: session_id }
  end

  def scoper_user_filters
    current_account.release_filters.my_filters(current_user, :release)
  end

  def cname
    @cname ||= controller_name.singularize
  end

  def accessible_permit_keys
    fields = [
      :email, :requester_id, :owner_id, :subject, :status, :priority, :group_id, :release_type,
      :planned_start_date_date, :planned_start_date_time, :planned_start_date, :planned_end_date_date,
      :planned_end_date_time, :planned_end_date, :planned_effort, :work_start_date_date, :work_start_date_time,
      :work_end_date_date, :work_end_date_time, :work_start_date, :work_end_date, :department_id, :email_config_id,
      :category, :sub_category, :item_category, :planned, :workspace_id, :description, :description_html, :created_at,
      cmdb_requests_attributes: cmdb_requests_attributes_permit_keys
    ] | itil_body_permit_keys
    fields |= [custom_field_attributes: custom_fields_permit_keys] if params[nscname][:custom_field_attributes]
    fields
  end

  def parent_module_name
    :release
  end

  def allowed_permit_action?
    [:create, :update, :close, :attach_ci, :apply_workspace, :move_workspace].include?(action_name.to_sym)
  end

  def redirect_to_ember_url
    redirect_to Itil::PcrPathHelper.ember_path('release'.freeze, params)
  end
end
