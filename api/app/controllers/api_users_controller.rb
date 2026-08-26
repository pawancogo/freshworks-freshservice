# frozen_string_literal: true
class ApiUsersController < ApiApplicationController
  include Users::Helper
  include UserDocumentsHelper

  skip_before_action :check_privilege, only: [:profile_image_no_blank, :requested_documents]
  before_action :load_objects, only: [:index]
  before_action_for_account :set_ordering_and_exclude_display_id, mode: :msp, only: [:workspaces]
  before_action :check_multi_entity_ui, :load_entities, only: [:entities]

  def show
    find_user(params[:id], params[:email])
    log_and_render_404 if @user.nil?
    @json_response = UserBlueprint.render(@user, { view: :private_show, root: :user })
    render '/json_response'
  end

  # this endpoint will fetch all the users including forgotten user and allows filtering on user id even if the user is a forgotten user
  def index
    @json_response = UserBlueprint.render(@items, { view: :ticket_index, root: :users })
    render '/json_response'
  end

  def workspaces
    @items = User.current.user_workspaces_exclude_global(:view_admin).includes(:workspace_logo)
    @items = @items.where.not(display_id:@exclude_display_id) if @exclude_display_id.present?
    @items = apply_search if params[:q].present?
    @items = apply_custom_ordering(@items)
    @items = @items.paginate(page: page, per_page: max_workspaces_per_page)
    log_and_render_404 and return if @items.blank? and params[:q].blank?
    @json_response = WorkspaceBlueprint.render_as_hash(@items, { view: :private_api, root: 'workspaces', meta: ListMetaBuilder.new(@items) }) if @items
    @json_response = @json_response.to_json
    render '/json_response', status: :ok
  end

  # Handle ACL once introduced
  def entities
    render_view(Entity::EntityBlueprint, @entities, :ok, { view: :autocomplete, root: 'entities', meta: ListMetaBuilder.new(@entities) })
  end

  def workspace_banner
    update_params = { preferences: { workspace: params[:banner_defaults].symbolize_keys }}
    user_update_sobj = UserUpdateService.new({ user_params: update_params.deep_symbolize_keys, user_id: params[:id], user_email: params[:email] })
    log_and_render_404 and return if user_update_sobj.user.nil?
    user = user_update_sobj.call
    @json_response = user.preferences[:workspace].to_json
    render '/json_response', status: :ok
  end

  def user_banner
    update_params = { preferences: { "#{params[:module]}": params[:banner_defaults].symbolize_keys }}
    user_update_sobj = UserUpdateService.new({ user_params: update_params, user_id: params[:id], user_email: params[:email] })
    log_and_render_404 and return if user_update_sobj.user.nil?
    user = user_update_sobj.call
    @json_response = user.preferences[:journey].to_json
    render '/json_response', status: :ok
  end

  def requested_documents
    @json_response = get_user_documents(@item)
    render '/json_response'
  end

  def nudges
    if current_user.eligible_for_nudge?
      render_data(UserNudges.new.fetch)
    else
      render_error_and_return(:forbidden)
    end
  end

  def profile_image_no_blank
    if Digest::MD5.hexdigest("actor_id:#{@item.id}") == params['hashval']
      avatar_url = @item.avatar_url_with_expiry(:thumb)
      if avatar_url.present?
        respond_to do |format|
          format.json do
            @json_response = {image_url: avatar_url}.to_json
            render '/json_response'
          end
          format.any { redirect_to avatar_url }
        end
      else
        render_no_image
      end
    else
      render_no_image
    end
  end

  def reporting_manager
    requester_rm = @item&.reporting_manager
    reporting_manager = {id: requester_rm.id, name: requester_rm.name, email: requester_rm.email} if requester_rm
    @json_response = (reporting_manager || {} ).to_json
    render '/json_response'
  end

  def star_workspace
    ids = current_user.starred_workspaces
    wks = params[:workspace_id].to_i
    unless ids.include?(wks)
      current_user.starred_workspaces = (ids << wks)
      current_user.update_columns(text_uc01: current_user.preferences_without_defaults)
    end
    response_payload = { success: true }
    @json_response = response_payload.to_json
    render '/json_response', status: :ok
  end

  def unstar_workspace
    ids = current_user.starred_workspaces
    wks = params[:workspace_id].to_i
    if ids.include?(wks)
      ids.delete(wks)
      current_user.starred_workspaces = ids
      current_user.update_columns(text_uc01: current_user.preferences_without_defaults)
    end
    response_payload = { success: true }
    @json_response = response_payload.to_json
    render '/json_response'
  end

  private

  def scoper
    if  action_name == 'requested_documents'
      current_account.all_users_including_guest
    else
      current_account.all_users
    end
  end

  def load_objects
    if params[:id]
      super(scoper.where(id: params[:id].split(',').map(&:to_i)))
    else
      super
    end
  end

  def render_no_image
    respond_to do |format|
      format.json do
        @json_response = {image_url: ''}.to_json
        render '/json_response'
      end
      format.any { render html: 'noimage' }
    end
  end

  def validate_url_params
    params.permit(*ApiConstants::DEFAULT_PARAMS, *ApiConstants::USER_SHOW_FIELDS)
  end

  def apply_search
    escaped_name = RailsFullSanitizer.sanitize(params[:q].strip)
    @items = @items.where('LOWER(name) LIKE ?', "%#{escaped_name.downcase}%")
  end

  def check_multi_entity_ui
    render_request_error(:require_feature, 403) unless current_account.multi_entity_ui?
  end

  def load_entities
    @entities = current_account.entities_from_cache
    if params[:q].present?
      escaped_name = RailsFullSanitizer.sanitize(params[:q].strip)
      @entities = @entities.where('LOWER(name) LIKE ?', "%#{escaped_name.downcase}%")
    end
    @entities = @entities.reorder(
      Arel.sql('CASE WHEN `primary` = 1 THEN 0 ELSE 1 END'),
      display_id: :desc
    )
    @entities = @entities.paginate(page: page, per_page: per_page)
  end

  def max_workspaces_per_page
    (params[:per_page] || Account.current.max_workspaces_limit).to_i
  end

  def apply_custom_order(items, ids)
    @order_by ||= 'created_at asc'
    return items.reorder(@order_by) if ids.empty?
    items.reorder(Arel.sql("CASE WHEN display_id IN (#{ActiveRecord::Base.send(:sanitize_sql_array, ids.join(','))}) THEN 0 ELSE 1 END"), @order_by)
  end
  def apply_custom_ordering(items)
    ids = current_user.starred_workspaces
    items = apply_custom_order(items, ids)
    items
  end
  def set_ordering_and_exclude_display_id
    @order_by = 'created_at desc'
    @exclude_display_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
  end
end
