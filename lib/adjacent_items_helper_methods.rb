# frozen_string_literal: true
module AdjacentItemsHelperMethods
  include Redis::TicketsRedis
  include AdjacentItemsHelperConstants
  include Redis::RedisKeys

  def set_adjacent_items?
    primary_check = (current_action?('filtered_index') || (private_index_action? && !count_only?)) && !wlm_filter?
    primary_check && @error_msg.blank?
  end

  def set_adjacent_items
    return if @items.blank?
    clear_adjacent_items
    tickets_list_push(redis_adjacents_key, @items&.collect { |item| item.display_id.to_s })
  end

  def find_adjacent_item(direction)
    find_item_in_redis(direction) || find_from_db(direction)
  end

  private

  def module_type
    @module_type ||= controller_name.singularize
  end

  def filter_strategy_hash
    @filter_strategy_hash ||= FILTER_STRATEGY[module_type.to_sym]
  end

  def wlm_filter?
    params[:filter_name].eql?('wlm')
  end

  def default_filter_name
    filter_strategy_hash[:default_filter_name]
  end

  def clear_adjacent_items
    remove_tickets_redis_key([redis_adjacents_key, redis_adjacents_meta_key])
  end

  def redis_adjacents_key
    prepare_redis_key(ADJACENTS[module_type.to_sym])
  end

  def redis_adjacents_meta_key
    prepare_redis_key(ADJACENTS_META[module_type.to_sym])
  end

  def redis_filters_key
    prepare_redis_key(FILTERS[module_type.to_sym])
  end

  def prepare_redis_key(key)
    key % { account_id: current_account.id, user_id: current_user.id, session_id: session[:session_id] }
  end

  def find_item_in_redis(direction)
    return nil if items_adjacents_list.blank?
    index = items_adjacents_list.index(@item.display_id.to_s)
    return nil if index.blank?
    new_index = index.send(SWITCHES[direction][:list_index_operator], 1)
    return items_adjacents_list[new_index] if item_within_bounds?(new_index)
    find_item_in_adjacent_pages(direction)
  end

  def item_within_bounds?(index)
    index < items_adjacents_list.size && index >= 0
  end

  def find_item_in_adjacent_pages(direction)
    begin
      filter_params = get_items_criteria
      return if filter_params.blank?

      return NO_ADJACENT_ITEMS_FLAG if no_adjacent_items_available?(direction, filter_params)

      adjacent_meta_data = get_adjacent_meta_data
      current_page = adjacent_meta_data.present? ? adjacent_meta_data[direction.to_s] : filter_params.fetch(:page, 1)
      new_page = current_page.to_i.send(SWITCHES[direction][:list_index_operator], 1) if current_page
      return unless new_page.to_i > 0

      filter_params[:page] = new_page
      items = fetch_adj_items_from_search(filter_params)
      return if items.blank?
      adding_to_list = items.collect { |item| item.display_id.to_s }
      adding_to_list.reverse! if direction == :prev
      tickets_list_push(redis_adjacents_key, adding_to_list, (SWITCHES[direction][:list_push]))
      adjacent_meta_data[direction.to_s] = new_page
      set_tickets_redis_key(redis_adjacents_meta_key, adjacent_meta_data.to_json, 3600)
      items.send(SWITCHES[direction][:which_end]).display_id
    rescue ::SearchService::Errors::RequestTimedOutException, ::SearchClient::Errors::RequestTimedOutException,
        ::SearchService::Errors::ServiceUnavailableException, ::SearchService::Errors::ServerNotUpException,
        ::SearchService::Errors::GatewayTimeoutException, ::Circuitbox::ServiceFailureError => e

      Rails.logger.error "ES Search Failed in adjacent items: #{e.class} - #{e.message} for account id #{Account.current.id} and user_id #{User.current.id}"
      NewRelic::Agent.notice_error(e, { message: "Error in Adjacent Items ES Filter Search - #{e.message}" })
    end
  end

  def get_items_criteria
    @adjacent_items_criteria ||= begin
      data_from_redis = get_tickets_redis_key(redis_filters_key)
      if data_from_redis
        filter_params = JSON.parse(data_from_redis)
        decode_stringified_json_filter_fields!(filter_params)
        filter_params.symbolize_keys!
        filter_params
      else
        build_adjacent_filter_params_from_cookie
      end
    end
  end

  def decode_stringified_json_filter_fields!(filter_params)
    filter_params['data_hash'] = JSON.parse(filter_params['data_hash']) if filter_params['data_hash'].present? && filter_params['data_hash'].is_a?(String)
    filter_params['advanced_data_hash'] = JSON.parse(filter_params['advanced_data_hash']).symbolize_keys if filter_params['advanced_data_hash'].present? && filter_params['advanced_data_hash'].is_a?(String)
  end

  def build_adjacent_filter_params_from_cookie
    return nil if filter_name_from_cookie.blank?

    filter_params = { filter_name: filter_name_from_cookie }
    return filter_params unless filter_name_from_cookie.to_i.to_s == filter_name_from_cookie

    @item_filter = current_account.public_send(filter_strategy_hash[:filter_method]).find_by(id: filter_name_from_cookie)
    return filter_params if  @item_filter.blank?

    @item_filter.query_hash = @item_filter.data[:data_hash]
    @item_filter.advanced_query_hash = @item_filter.data[:advanced_data_hash]
    filter_params.merge!(@item_filter.attributes['data'])
    filter_params
  end

  def no_adjacent_items_available?(direction, filter_params)
    direction == :prev && (filter_params[:page].blank? || filter_params[:page] == 1)
  end

  def get_adjacent_meta_data
    adjacent_meta_data = get_tickets_redis_key(redis_adjacents_meta_key)
    adjacent_meta_data.present? ? JSON.parse(adjacent_meta_data) : {}
  end

  def fetch_adj_items_from_search(filter_params)
    filter_params[:type] = module_type
    filter_class = filter_strategy_hash[:class]
    @es_filter_obj = filter_class.new(filter_params)
    @es_filter_obj.filter(filter_params[:advanced_data_hash].present?)
  end

  def items_adjacents_list
    @items_adjacents_list ||= ticket_list_members(redis_adjacents_key)
  end

  def filter_name_from_cookie
    @filter_name_from_cookie ||= cookies[filter_strategy_hash[:filter_cookie_key_name]]
  end

  def find_from_db(direction)
    return NO_ADJACENT_ITEMS_FLAG if filter_name_from_cookie != default_filter_name
    filter_class = filter_strategy_hash[:default_search_filter]
    method_name  = filter_strategy_hash[:get_search_filter_params]
    default_val  = filter_strategy_hash[:default_filter_name]

    query_hash = filter_class.new.public_send(method_name, default_val)
    filter_params = {
      filter_name: default_val,
      data_hash: query_hash.is_a?(Array) ? query_hash.dup : query_hash,
      wf_order: 'created_at',
      wf_order_type: 'desc'
    }

    filtered_items = current_account
    .send(filter_strategy_hash[:model_association_name])
    .permissible(current_user)
    .filter_records(params: filter_params, filter: filter_class)

    next_item = filtered_items
    .where("id #{SWITCHES[direction][:sql_operator]} ?", @item.id)
    .send(SWITCHES[direction][:which_end])

    next_item&.display_id || NO_ADJACENT_ITEMS_FLAG
  end
end
