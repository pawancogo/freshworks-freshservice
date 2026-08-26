# frozen_string_literal: true
class CannedResponsesController < ApiApplicationController
  include HelpdeskAccessMethods
  include Helpdesk::CannedResponsesHelper

  before_action :access_denied, only: :search, unless: :private_api?

  around_replica_for(actions: %i[index show], options: { unless: :need_to_parse_placeholders? })
  before_action :validate_filter_params, only: [:index, :search]
  before_action :load_ticket, :verify_ticket_permission, only: :show, if: -> { params[:ticket_id].present? }
  before_action :parse_canned_response_content, only: :show, if: :need_to_parse_placeholders?
  before_action :validate_workspace_id, if: -> { Workspace.multi_workspace_mode? }

  def index
    super
    render_view(Admin::CannedResponseBlueprint, @items, 200, { view: :public_index, root: :canned_responses })
  end

  def show
    if @item&.visible_to_me?
      render_view(Admin::CannedResponseBlueprint, @item, 200, { view: :public_show, root: :canned_response })
    else
      log_and_render_404
    end
  end

  def search
    items = accessible_from_es(Admin::CannedResponses::Response, {load: Admin::CannedResponses::Response::INCLUDE_ASSOCIATIONS_BY_CLASS}, default_visiblity, 'raw_title')
    search_query = Workspace.multi_workspace_mode? ? ws_search_query : ["#{Admin::CannedResponses::Response.table_name}.title like ?", "%#{params[:search_string]}%"]
    items = accessible_elements(scoper, query_hash(Admin::CannedResponses::Response.name, Admin::CannedResponses::Response.table_name, search_query, [:folder, { helpdesk_accessible: [:group_accesses, :user_accesses] }])) if items.blank?
    options = { view: :insert_to_ticket, root: :canned_responses, meta: { editable_ids: get_editable_canned_responses(items) } }
    render_view(Admin::CannedResponseBlueprint, items, 200, options)
  end

  private

  def scoper
    current_account.canned_responses
  end


  def ws_search_query
    if params[:workspace_id].present? && params[:workspace_id].to_i != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      ['admin_canned_responses.title like ? and admin_canned_responses.workspace_id IN (?)', "%#{params[:search_string]}%", workspace_ids]
    else
      ['admin_canned_responses.title like ? and admin_canned_responses.workspace_id IN (?)', "%#{params[:search_string]}%", accessible_ws]
    end
  end

  def load_ticket
    @ticket = current_account.tickets.find_by(display_id: params[:ticket_id])
    log_and_render_404 unless @ticket
  end

  def verify_ticket_permission
    access_denied unless User.current.has_ticket_permission?(@ticket)
  end

  def load_objects(items = scoper)
    items = items.where(id: params[:recent_ids].split(',')) if private_api? && params.key?(:recent_ids)
    condition = (Workspace.multi_workspace_mode? && params[:workspace_id].present?) ? ['`admin_canned_responses`.workspace_id in (?)', workspace_ids] : nil
    items = accessible_elements(items, query_hash(Admin::CannedResponses::Response.name, Admin::CannedResponses::Response.table_name, condition, WorkspaceStrategies::Helpers::CannedResponse.fetch(:preload_associations)))
    super(items)
  end

  def validate_workspace_id
    render_errors({ workspace_id: :invalid_id}, {id: params[:workspace_id].to_i}) if Workspace.multi_workspace_mode? && params[:workspace_id].present? && accessible_ws.exclude?(params[:workspace_id].to_i) && params[:workspace_id].to_i != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def validate_filter_params
    additional_fields = Workspace.multi_workspace_mode? ? [:recent_ids, :search_string, :workspace_id] : [:recent_ids, :search_string]
    super(additional_fields)
  end

  def need_to_parse_placeholders?
    params[:ticket_id].present? || params[:new_ticket].present?
  end

  def parse_canned_response_content
    content = @item.content_html
    render_hash = { 'ticket' => @ticket, 'service_desk_name_source' => { entity: @ticket, recipient: User.current } }
    render_hash.merge!(WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('ws_service_desk_name', @ticket))
    if content.match?(/approval/i)
      approval = @ticket&.get_final_approval
      render_hash['approval'] = approval if approval
    end
    template_metadata = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('resolve_template_metadata', User.current)
    @item.content_html = Liquid::TemplateWrapper.parse(content).render(render_hash, **template_metadata)
  end

  def accessible_ws
    @accessible_ws ||= WorkspaceStrategies::Helpers::CannedResponse.fetch(:accessible_ws, current_user)
  end

  def ws_ids_for_search
    workspace_ids.join(',')
  end

  def workspace_ids
    WorkspaceStrategies::Helpers::CannedResponse.fetch(:item_scoped_workspace_ids, [params[:workspace_id].to_i])
  end

  def allowed_to_access?
    return true if global_workspace_canned_response_access?
    super
  end

  def global_workspace_canned_response_access?
    return false unless show? && Account.current.msp_account_with_client_acl?
    item = scoper.find_by(id: params[:id])
    return false unless item&.workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    # User must have manage_tickets privilege in at least one client
    current_user.privilege?(:manage_tickets, nil, options: { check_for_any_workspace: true })
  end
end
