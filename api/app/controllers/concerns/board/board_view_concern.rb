# frozen_string_literal: true
module Board::BoardViewConcern
  extend ActiveSupport::Concern

  included do
    around_replica_for(actions: %i[board_view])
    before_action :validate_board_view_params, only: [:board_view]
    before_action :sanitize_params_for_board_view, only: [:board_view]
    skip_before_action :before_load_object, :load_object, :after_load_object, only: [:board_view]
  end

  def board_view
    return fetch_count_from_es if count_only?
    fetch_data_for_board_ui
    preload_association = [{flexifield: :flexifield_def}]
    preload_association << :schema_less_ticket
    ActiveRecord::Associations::Preloader.new(records: Array(@items), associations: preload_association).call
    editable_ids = @items.each_with_object([]) do |item, ids|
      ids << item.display_id if User.current.privilege?(editable_privilege, item)
    end
    pagy_obj = defined?(@pagy) ? @pagy : @es_filter_obj
    meta = { offset: pagy_obj.offset, has_next: pagy_obj.next.present?, editable_ids: editable_ids }
    render_view(blue_print, @items, :ok, view: :board_ui_private, root: response_root_key, include: params[:include], meta: meta)
  end

  private

  def validate_board_view_params
    permitted_fields = board_view_permitted_params
    params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, *permitted_fields)
    @view = board_view_validation.new(params, nil, string_request_params?)
    render_errors(@view.errors, @view.error_options) unless @view.valid?
  end

  def sanitize_params_for_board_view
    params[:include] = params[:include].split(',').map!(&:strip) if params[:include]
    if params[:query_hash].present?
      system_format = query_hash_handler.new(JSON.parse(params[:query_hash]), current_context).to_system_format
      params[:query_hash] = system_format.to_json
    end
    ParamsHelper.assign_and_clean_params({
      query_hash: :data_hash,
      filter: :filter_name,
      order_type: :wf_order_type,
      order_by: :wf_order
    }, params)
  end

  def fetch_data_for_board_ui
    accessible_items = current_account.safe_send(table_name).permissible(current_user)
    # preload for other modules (itil) when introduced.
    params[:pagy] = true
    params[:board_preload_associations] = true
    params[:select_only] = select_only
    load_board_custom_sort
    load_search_preload
    items = fetch_matching_tickets(accessible_items, filter_type)
    # when fetched from ES, items will be of Array type and in other cases of Active Record type
    (fetch_from_es? && items.is_a?(Array)) ? (@items = items) : (@pagy, @items = pagy_countless(items, page: ((page < 1) ? 1 : page), items: per_page))
    accessible_items
  end

  def load_board_custom_sort
    return unless params[:board_id] && params[:column_id]
    board = params[:board_id].integer? ? current_account.send(board_type).visible_to_user(current_user).find_by(id: params[:board_id]) : load_default_board
    column = board.columns.find_by(column_id: params[:column_id]) if board
    params[:custom_sort] = construct_custom_sort(column) if column&.card_order
  end

  def load_default_board
    return unless Board::Constants::DEFAULT_BOARD_NAME_KEYS.include?(params[:board_id])
    current_user.agent.default_boards.find_by(name: params[:board_id])
  end

  def construct_custom_sort(column)
    # order is reversed as it is custom sorted in DESC order so that the results will have custom sorted items on top.
    order = column.card_order.reverse
    ordered_list = order.each_with_object(''.dup) do |id, list|
      list << "#{id},"
    end
    ordered_list.chomp!(',')
    "FIELD(display_id, #{ActiveRecord::Base.send(:sanitize_sql_array, ordered_list)}) DESC"
  end

  # Used only for tickets module
  def load_search_preload
    return unless fetch_from_es? && params[:include]
    params[:search_preload_models] = params[:include].each_with_object([]) do |key, arr|
      case key
      when 'stats'
        arr << :ticket_states
      when 'requester'
        arr << :requester_only_fetch_name
      when 'responder'
        arr << :responder_fetch_selected_only
      else
        arr << key.to_sym
      end
    end
  end
end
