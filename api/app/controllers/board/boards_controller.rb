# frozen_string_literal: true
class Board::BoardsController < ApiApplicationController
  include DefaultLocaleConcern
  include Board::CommonBoardMethods
  include Board::ColumnUtil

  around_replica_for(actions: %i[index show])
  before_action :check_user_permission, only: [:destroy, :update]
  before_action :process_update_board, only: :update
  before_action :validate_column_config, only: :configure_column

  def create
    if @item.save
      @response_data = { board: transform_single_response(private_api?) }
      render_201_with_location(template_name: '/response')
    else
      render_custom_errors(@item)
    end
  end

  def update
    if @item.save
      @response_data = { board: transform_single_response(private_api?) }
      render '/response'
    else
      render_custom_errors(@item)
    end
  end

  def show
    @response_data = { board: transform_single_response(private_api?) }
    render '/response'
  end

  def index
    super
    render '/response'
  end

  def configure_column
    column = set_card_order(@item, params[cname])
    if column.errors.empty?
      @response_data = { success: true }
      render '/response', status: 200
    else
      render_errors(column.errors)
    end
  end

  private

  def allowed_permit_action?
    action_name.eql?('configure_column')
  end

  def accessible_permit_keys
    PERMITTED_COLUMN_CONFIG
  end

  def check_user_permission
    access_denied unless @item.accessible.user_id == current_user.id || privilege?(:manage_agents)
  end

  def validate_params
    permitted_fields = (@item&.default?) ? PERMITTED_DEFAULT_BOARD_FIELDS : PERMITTED_FIELDS
    params[cname].permit(permitted_fields)
    board = Board::FilterValidation.new(params[cname])
    render_custom_errors(board, true) unless board.valid?(action)
  end

  def sanitize_params
    set_visibility
    ParamsHelper.assign_and_clean_params({name: :filter_name, query_hash: :data_hash}, params[cname])
    params[cname][:data_hash] = [] if params[cname].key?(:data_hash) && params[cname][:data_hash].nil?
    # module_type is required in params when we start to support multiple modules.
    params[cname][:module_type] = MODULE_NAME_VS_TYPE[:ticket]
  end

  def set_visibility
    return unless params[cname].key?(:visibility)
    visibility = params[cname].delete(:visibility)
    group_id = params[cname].delete(:group_id)
    unless privilege?(:manage_agents)
      visibility = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
      group_id = nil
    end
    params[cname][:visibility] = { visibility: visibility, user_id: current_user.id, group_id: group_id }
  end

  def build_object
    set_model_query_hash
    @item = MODULE_TYPE_VS_BOARD_MODEL[params[cname][:module_type]].deserialize_from_params(params[cname])
    @item.workspace_id = params[cname][:workspace_id]
    @item.visibility = params[cname][:visibility]
    set_column_sort(params[cname][:parent_id])
    render_custom_errors(@item) if @item.validate!
  end

  def set_model_query_hash
    return unless params[cname].key?(:data_hash)
    # module_type is required in params when we start to support multiple modules. For now we support only Tickets Module.
    params[cname][:wf_model] = MODULE_TYPE_VS_MODEL[params[cname][:module_type]]
    # TODO: Query hash handling to be supported for other modules when introduced.
    params[cname][:data_hash] = ::Ticket::TicketFilterQueryHash.new(params[cname][:data_hash], current_context).to_system_format
  end

  # Used for "Save As" functionality where we will clone column custom sort to the new board from parent board.
  def set_column_sort(parent_board_id)
    return unless parent_board_id
    parent_item = load_parent_item(parent_board_id)
    @item.errors.add(:parent_id, I18n.t('boards.errors.clone_column_sort_failure')) and return unless parent_item
    set_custom_columns(parent_item) # if parent_item.data[:column_type].eql?(params[:column_type])  # When we support multiple column_types.
  end

  def load_parent_item(parent_board_id)
    return current_account.boards.visible_to_user(current_user).find_by(id: parent_board_id) if parent_board_id.integer?
    current_user.agent.default_boards.find_by(name: parent_board_id)
  end

  def set_custom_columns(parent_item)
    parent_item.columns.each do |column|
      @item.columns << column.dup
    end
  end

  def set_workspace_id
    params[:workspace_id] = @item[:workspace_id]
  end

  def process_update_board
    reset_custom_sort
    set_model_query_hash
    @item.deserialize_from_params(params[cname])
    @item.visibility = params[cname][:visibility] if params[cname][:visibility].present?
    render_custom_errors(@item) if @item.errors? || @item.validate!
  end

  def validate_column_config
    config = Board::ConfigValidation.new(params[cname])
    render_custom_errors(config, true) unless config.valid?
  end

  def reset_custom_sort
    return unless params[cname][:custom_sort].eql?(false)
    @item.errors.add(:custom_sort, I18n.t('boards.errors.custom_sort_failure')) unless @item.columns.destroy_all
  end

  def load_object
    @item = params[:id].integer? ? current_account.boards.visible_to_user(current_user).find_by(id: params[:id]) : load_default_board
    set_workspace_id unless @item.nil?
    log_and_render_404 if @item.nil?
  end

  def load_default_board
    return unless DEFAULT_BOARD_NAME_KEYS.include?(params[:id])
    current_user.agent.default_boards.find_by(name: params[:id]) || seed_default_board(params[:id])
  end

  def load_objects
    # module_type is required in params when we start to support multiple modules.
    params[:module_type] = MODULE_NAME_VS_TYPE[:ticket]
    custom_boards = get_custom_boards
    default_boards = MODULE_TYPE_VS_BOARD_MODEL[params[:module_type]].send(:default_boards)
    boards = default_boards + custom_boards
    @response_data = { boards: boards }
  end

  def get_custom_boards
    MODULE_TYPE_VS_BOARD_MODEL[params[:module_type]].send("my_#{MODULE_TYPE_VS_NAME[params[:module_type]]}_boards".to_sym, current_user).map do |board|
      { id: board.id, name: board.name, editable: board.can_manage?(current_user), default: false }
    end
  end

  def transform_single_response(meta = false)
    item = required_attributes
    return item unless item[:query_hash]
    # transform query hash to a presentable form. TODO: To be supported for other modules when introduced.
    result_hash = ::Ticket::TicketFilterQueryHash.new(item[:query_hash], current_context).to_json
    item[:query_hash] = result_hash[:query_hash]
    return item unless meta
    item[:meta] = get_column_mappings
    item[:meta].merge!(result_hash[:meta]) unless result_hash[:meta].blank?
    item
  end

  def required_attributes
    Board::BoardBlueprint.render_as_hash(@item, view: :public_api)
  end

  def validatable_workspace_id
    # changing it to nil, as ACL check need not be done for local transactional modules with global_workspace context.
    (params[:workspace_id]&.to_s == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s) ? nil : params[:workspace_id]
  end
end
