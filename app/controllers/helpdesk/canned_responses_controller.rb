class Helpdesk::CannedResponsesController < ApplicationController

  include HelpdeskAccessMethods
  include Helpdesk::Accessible::ElasticSearchMethods
  include Helpdesk::CannedResponsesHelper
  before_action :load_canned_response, only: :show
  before_action :check_ws_acess, only: [:show]
  before_action :set_native_mobile, only: [:show, :index]
  before_action :load_ticket , if: :ticket_present?
  before_action :load_workspace_id
  helper_method :format_canned_search_results

  def index
    if accessible_ws.include?(@workspace_id.to_i)
      @ca_responses = accessible_from_es(Admin::CannedResponses::Response, {load: Admin::CannedResponses::Response::INCLUDE_ASSOCIATIONS_BY_CLASS, size: 300}, default_visiblity, "raw_title")
      query = @workspace_id.present? ? list_ws_query : nil
      @ca_responses = accessible_elements(scoper, query_hash('Admin::CannedResponses::Response', 'admin_canned_responses', query, [:folder, :helpdesk_accessible])) if @ca_responses.nil?
    else
      @ca_responses = []
    end
    ca_folder_fields = [:visible_responses_count, :display_name, :workspace_id]
    folders = @ca_responses.map(&:folder)
    @ca_folders = folders.uniq.sort_by{|folder | [folder.folder_type,folder.name]}
    workspace_ids =  @ca_folders.map(&:workspace_id).uniq
    @ca_folders.each do |folder|
      folder.visible_responses_count = folders.count(folder)
    end
    unless params[:recent_ids].blank?
      recent_ids = params[:recent_ids].split(",")
      @recents = @ca_responses.select {|ca_resp| recent_ids.include?(ca_resp.id.to_s)}
    end
    response_json = {
      recents: @recents.as_json(root: false),
      ca_folders: @ca_folders.as_json(methods: ca_folder_fields, root: false),
      ca_responses: format_canned_search_results(@ca_responses).group_by { |res| res['folder_id'] }
    }
    response_json.merge!(workspace_data: Account.current.ws_logo_from_cache.map { |w_id, w| w if workspace_ids.include?(w_id.to_i) }.compact)
    respond_to do |format|
      format.json do
        render json: response_json
      end
      format.nmobile {
        canned_responses = @ca_responses.map{ |canned_response| canned_response.to_mob_json }
        render :json => canned_responses
      }
    end
  end

  def show
    if params["ticket_ids"]&.present?
      params["ticket_ids"] = JSON.parse params["ticket_ids"] rescue nil
    end
    @template_content  = render_parsed_content
    @attachments       = @ca_resp.attachments_sharable  
    respond_to do |format|
      format.html { render partial: '/helpdesk/tickets/components/insert_canned_response' }
      format.json do
        render json: @ca_resp.as_json(methods: [:attachments_sharable], root: false)
      end
      format.nmobile{ render :json => @template_content }
    end
  end

  def search
    @ca_responses = accessible_from_es(Admin::CannedResponses::Response, {:load => Admin::CannedResponses::Response::INCLUDE_ASSOCIATIONS_BY_CLASS}, default_visiblity, "raw_title")
    query = @workspace_id.present? ? search_ws_query : ["`admin_canned_responses`.title like ?", "%#{params[:search_string]}%"]
    @ca_responses = accessible_elements(scoper, query_hash('Admin::CannedResponses::Response', 'admin_canned_responses', query, [:folder, :helpdesk_accessible])) if @ca_responses.nil?
    respond_to do |format|
      format.json do
        render json: format_canned_search_results(@ca_responses)
      end
    end
  end

  def canned_responses_list
    render partial: "helpdesk/tickets/components/ticket_canned_responses"
  end

  def canned_details_modal
    render partial: "helpdesk/tickets/components/canned_details_modal"
  end

  protected

  def scoper
    current_account.canned_responses
  end

  def render_parsed_content
    content = @ca_resp.content_html
    service_desk_name_data = { entity: @ticket, recipient: User.current }
    if ticket_present?
      render_hash = { 'ticket' => @ticket, 'service_desk_name_source' => service_desk_name_data }
      render_hash.merge!(WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('ws_service_desk_name', @ticket))
      render_hash.update({'approval' => @ticket.get_final_approval}) if @ticket.respond_to?(:approvals) && content =~ /approval/i
      template_metadata = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('resolve_template_metadata', User.current)
      Liquid::TemplateWrapper.parse(content).render(render_hash, **template_metadata)
      # Liquid::Template.parse(content).render('ticket' => @ticket, 'service_desk_name' => @ticket.account.portal_name)
    else
      params[:tkt_cr].present? ? Liquid::TemplateWrapper.parse(content).render('ticket' => nil, 'service_desk_name_source' => service_desk_name_data) : content
    end
  end

  def load_ticket
    @ticket = current_account.tickets.find_by(display_id: params[:id])
  end

  def load_workspace_id
    @workspace_id = @ticket&.workspace_id || params[:workspace_id]
  end

  def search_ws_query
    @workspace_id.to_i.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? ["`admin_canned_responses`.title like ? and `admin_canned_responses`.workspace_id in (?)", "%#{params[:search_string]}%", accessible_ws] : ["`admin_canned_responses`.title like ? and `admin_canned_responses`.workspace_id = ?", "%#{params[:search_string]}%", @workspace_id]
  end

  def list_ws_query
    @workspace_id.to_i.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? ["`admin_canned_responses`.workspace_id in (?)", accessible_ws] : ["`admin_canned_responses`.workspace_id = ?", @workspace_id]
  end

  def load_canned_response
    @ca_resp = scoper.find_by(id: params[:ca_resp_id])
    render body: "" and return unless @ca_resp and @ca_resp.visible_to_me?
  end

  def check_ws_acess
    render body: "" and return if Workspace.multi_workspace_mode? && !accessible_ws.include?(@ca_resp.workspace_id.to_i)
  end

  def ticket_present?
    !params[:id].blank?
  end
  
  def default_visiblity
    {:global_type => true, :user_type => true, :group_type => true}
  end

  def format_canned_search_results(search_results)
    return search_results.map do |canned_response|
      formatted_canned = canned_response.as_json({ root: false, only: [:id, :title, :content, :folder_id] })
      formatted_canned['visible_to_me'] = vizible_to_me?(canned_response)
      formatted_canned['has_validation_errors'] = ((Liquid::Template.parse(canned_response.content) && false) rescue true)  # we show a warning state in canned card if error in template

      formatted_canned
    end
  end

  def accessible_ws
    @accessible_ws ||= User.current.user_workspaces(:manage_tickets).map(&:display_id)
  end
end
