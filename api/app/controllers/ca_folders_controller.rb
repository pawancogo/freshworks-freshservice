# frozen_string_literal: true
class CaFoldersController < ApiApplicationController
  include Helpdesk::CannedResponsesHelper

  skip_before_action :load_object, only: :autocomplete
  before_action :access_denied, only: :autocomplete, unless: :private_api?
  before_action :validate_workspace_id, if: -> { Workspace.multi_workspace_mode? }

  around_replica_for(actions: %i[index show autocomplete])

  def index
    super
    ActiveRecord::Associations::Preloader.new(records: Array(@items), associations: [:workspace]).call if Workspace.multi_workspace_mode?
    render_view(Admin::CrFolderBlueprint, @items, 200, { view: :public_index, root: :canned_response_folders })
  end

  def show
    render_view(Admin::CrFolderBlueprint, @item, 200, { view: :public_show, root: :canned_response_folder })
  end

  def canned_responses
    responses = @responses.select { |item| item.folder_id == params[:id].to_i }
    options = { view: :public_index, root: :canned_responses }
    if insert_to_ticket?
      options[:view] = :insert_to_ticket
      options[:meta] = { editable_ids: get_editable_canned_responses(responses) }
    end
    render_view(Admin::CannedResponseBlueprint, responses, 200, options)
  end

  def autocomplete
    ids = current_account.canned_response_folders.where('name like ?', "%#{params[:q]}%").ids if params[:q].present?
    to_include = Workspace.multi_workspace_mode? ? [{ folder: [:workspace] }] : [:folder]
    query = nil
    if Workspace.multi_workspace_mode?
      workspace_ids = params[:workspace_id].present? ? WorkspaceStrategies::Helpers::CannedResponse.fetch(:item_scoped_workspace_ids, [params[:workspace_id].to_i]) : accessible_ws
      query = ['workspace_id in (?)', workspace_ids]
    end
    if ids.present?
      responses = accessible_elements(current_account.canned_responses.where(folder_id: ids), query_hash(Admin::CannedResponses::Response.name, Admin::CannedResponses::Response.table_name, query, to_include))
      folders = responses.map(&:folder)
      results = folders.uniq.map do |f|
        f_hash = { id: f.id, name: f.display_name, responses_count: folders.count(f) }
        f_hash.merge!({workspace_id: f.workspace_id, workspace_name:  f.workspace.name}) if Workspace.multi_workspace_mode?
        f_hash
      end
    end
    @response_data = { canned_response_folders:  results || [] }
    render '/response'
  end

  private

  def scoper
    to_include = insert_to_ticket? ? [:folder, { helpdesk_accessible: [:group_accesses, :user_accesses] }] : [:folder, :helpdesk_accessible]
    query = nil
    if Workspace.multi_workspace_mode?
      ws_id = params[:workspace_id]
      workspace_ids = ws_id.present? ? WorkspaceStrategies::Helpers::CannedResponse.fetch(:item_scoped_workspace_ids, [ws_id.to_i]) : accessible_ws
      query = workspace_ids.present? ? ['workspace_id in (?)', workspace_ids] : ''
    end
    @responses = accessible_elements(current_account.canned_responses, query_hash(Admin::CannedResponses::Response.name, Admin::CannedResponses::Response.table_name, query , to_include))
    folders = @responses.map(&:folder)
    @items = folders.uniq.sort_by { |folder| [folder.workspace_id.to_i, folder.folder_type, folder.name] }
    @items.each do |folder|
      folder.visible_responses_count = folders.count(folder)
    end
  end

  def load_object
    @item = scoper.detect { |item| item.id == params[:id].to_i }
    log_and_render_404 unless @item
  end

  def insert_to_ticket?
    private_api? && params[:insert_to_ticket].eql?('true')
  end

  def accessible_ws
    @accessible_ws ||= WorkspaceStrategies::Helpers::CannedResponse.fetch(:accessible_ws, current_user)
  end

  def validate_filter_params
    additional_fields = [:workspace_id]
    super(additional_fields)
  end

  def validatable_workspace_id
    params[:workspace_id] = WorkspaceStrategies::Helpers::CannedResponse.fetch(:default_ws_id_param) if !private_api? && action.eql?(:index) && Workspace.multi_workspace_mode? && params[:workspace_id].blank?
    super
  end

  def validate_workspace_id
    render_errors({ workspace_id: :invalid_id}, {id: params[:workspace_id].to_i}) if Workspace.multi_workspace_mode? && params[:workspace_id].present? && accessible_ws.exclude?(params[:workspace_id].to_i)
  end
end
