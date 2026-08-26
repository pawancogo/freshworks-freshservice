module Itil::ItilFilterControllerMethods

  def self.included(base)
    base.send :before_action, :cache_filter_opts, only: :refresh_filter_fields
    base.send :before_action, :cache_selected_filter, :load_cached_filters , :load_filter, only: [:index, :common_filter_options, :refresh_filter_fields]
    base.send :before_action, :cache_filter_params, :set_default_filter, only: [:custom_search]
  end

  def is_num?(str)
      Integer(str)
    rescue ArgumentError
      false
    else
      true
  end
    
  def custom_search
    params[:html_format] = true
    @items = current_account.send(module_type.pluralize).permissible(current_user).filter_records(params: params, filter: Itil::Filters.const_get("Custom#{cname.camelize}Filter"))
    respond_to do|format|
      format.js {
        render :partial => "itil/shared/custom_search", :locals => {:mod => "#{cname}"}    
      }
      format.nmobile {
        render json: { results: @items.map(&:to_mob_json_index) }
      }
    end
  end

  def common_filter_options
    workspace_id = @common_filter.query_hash.detect { |x| x['condition'].eql?('workspace_id') }&.dig('value') || Workspace.mode_based_workspace_id
    common_filter_params(workspace_id)
    render :partial => "itil/shared/common_filter_options", :locals => { :current_filter => @common_filter, :mod => "#{cname.pluralize}" }
  end

  def full_paginate
    total_entries = params[:total_entries]
    if(total_entries.blank? || total_entries.to_i == 0)
      load_cached_filters
      load_filter
      @common_filter = current_account.send("#{cname}_filters").new(Itil::Filters.const_get("Custom#{cname.camelize}Filter")::MODEL_NAME)
      @common_filter.deserialize_from_params(params)
      joins = @common_filter.get_joins(@common_filter.sql_conditions)
      total_entries = current_account.send(module_type.pluralize).permissible(current_user).joins(joins).where(@common_filter.sql_conditions).count
    end
    instance_variable_set("@#{cname}_count", total_entries.to_i)
  end

  def custom_view_save
    # https://freshworks.freshrelease.com/ws/FS/tasks/FS-110947
    filter = current_account.user_accesses.filter_accesses.find_by(accessible_id: view_context.current_filter)
    # Edit
    if params[:operation] and (params[:operation] == "edit") and !filter.nil?
      filter = filter.accessible
      render :partial => "itil/shared/customview/new",
             :locals => { :filter_name => filter.name, :visible_to => filter.accessible, :mod=> "#{cname.camelize}", 
                          :filter_id => filter.id, :operation => 'update_filter'}
    # New
    else
      render :partial => "itil/shared/customview/new", :locals => {:mod => "#{cname.camelize}", :filter_id => nil, :operation => 'save_filter'}
    end
  end

  def custom_filter?
    params[:filter_key].blank? and params[:filter_name].blank? 
  end

  def load_cached_filters
    if custom_filter?
      @cached_filter_data =  get_cached_filters
      if @cached_filter_data
        @cached_filter_data.symbolize_keys!
        handle_unsaved_view
        @common_filter = current_account.send("#{cname}_filters").new(Itil::Filters.const_get("Custom#{cname.camelize}Filter")::MODEL_NAME)
        @common_filter = @common_filter.deserialize_from_params(@cached_filter_data)
        @common_filter.query_hash = JSON.parse(@cached_filter_data[:data_hash]) unless @cached_filter_data[:data_hash].blank?
        params[:workspace_id] = @common_filter.workspace_id
        params.merge!(@cached_filter_data.except(:format)) # Format exception can be removed as we are deleting format before caching in cache_filter_params method.
      end
    else 
      remove_tickets_redis_key(redis_key)
    end
  end

  def clear_cached_filters
    remove_tickets_redis_key(redis_key)
  end

  def get_cached_filters
      tries = 3
      count = 0
      begin
        filters_str = get_tickets_redis_key(redis_key)
        Rails.logger.info "In get_cached_filters - filters_str : #{filters_str.inspect}"
        JSON.parse(filters_str) if filters_str
      rescue Exception => e
        NewRelic::Agent.notice_error(e, {:key => (redis_key), 
          :value => filters_str,
          :class => filters_str.class.name,
          :uri => request.url,
          :referer => request.referer,
          :count => count,
          :description => "Redis issue"})
        if count<tries
          count += 1
          retry
        else
          return
        end
      end
  end

  def load_filter
    return if @cached_filter_data
      filter_name = itil_current_filter
      if !is_num?(filter_name)
        load_default_filter(filter_name)
        params[:data_hash] = @common_filter.query_hash if default_filters_v2?
      else
        @common_filter = current_account.send("#{cname}_filters").find_by(id: filter_name)
        if @common_filter.nil? or !@common_filter.has_permission?(current_user)
          load_default_filter("#{cname.classify}::Filter".constantize::DEFAULT_FILTER)
          set_cookies and return
        end
        @common_filter.query_hash = @common_filter.data[:data_hash]
        params[:workspace_id] = @common_filter.workspace_id
        if wf_order_and_type?
          params.merge!(@common_filter.attributes["data"].except(:wf_order, :wf_order_type))
        else
          params.merge!(@common_filter.attributes["data"])
        end
      end
      set_cookies
  end

  # Common for PCR. Overrided in module controllers
  def default_filters_v2?
    false
  end

  def wf_order_and_type?(module_type = cname.to_sym)
    [:problem, :change, :release].include?(module_type) && params[:wf_order] && params[:wf_order_type]
  end

  def load_lookup_user_data
    data_hash = @common_filter.data[:data_hash]
    data_hash.each do |query|
      next unless query['datasource']
      lookup_hash = {}
      ids = query['value'].map { |v| v['id'] }
      if query['datasource'].to_i.in?(LookupFields::Constants::USER_LOOKUP_DATASOURCES)
        users = Account.current.all_users.where(id: ids).select(:id, :name, :string_uc02)
        users.each do |user|
          lookup_hash.merge!({user.id => user.name})
        end
      else
        lookup_hash = LookupFields::ViewHandler.get_datasource_value(query['datasource'].to_i, ids).to_h
      end
      query = get_meta_lookup_value(query, lookup_hash)
      data_hash.reject! { |q| q['ff_name'] == query['ff_name'] } if query['value'].length == 0
    end
  end

  def get_meta_lookup_value(query, lookup_hash)
    query['value'].each do |val|
      if lookup_hash[val['id']&.to_i]
        val['value'] = lookup_hash[val['id']&.to_i]
      else
        query['value'].reject! { |v| v['id'] == val['id'] }
      end
    end
    query
  end

  def load_default_filter(filter_name)
    params[:filter_name] = filter_name
    @common_filter = current_account.send("#{cname}_filters").new(Itil::Filters.const_get("Custom#{cname.camelize}Filter")::MODEL_NAME)
    @common_filter.query_hash = @common_filter.default_filter(filter_name)
    accessible = current_account.user_accesses.filter_accesses.new
    accessible.visibility = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
    @common_filter.accessibles << accessible
    if Workspace.single_workspace_mode
      params[:workspace_id] = Workspace.primary_workspace_display_id
    elsif Workspace.multi_workspace_mode?
      params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    end
  end

  def cache_filter_params
    return if params[:filter_name].eql?('wlm')
    filter_params = params.clone
    filter_params.delete(:action)
    filter_params.delete(:controller)
    filter_params.delete(:list_headers)
    filter_params.delete(:format)
    filter_params.delete(:cache) if params[:cache].eql?('true') && (params['data_hash'].blank? || params[:wf_type].present?)
    if filter_params['workspace_changed']
      parsed_response = ActiveSupport::JSON.decode(filter_params['data_hash'])
      ws_id = parsed_response.detect { |filter| filter['condition'].eql?('workspace_id') }&.dig('value') || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      @curr_workspace = Account.current.workspaces_from_cache_by_display_ids[ws_id.to_i]
      cust_fields = @curr_workspace.safe_send("memoized_all_#{cname}_fields_by_name").collect { |f_name, field| f_name if !field.is_default_field? }.compact
      parsed_response.reject! { |act_hsh| act_hsh if act_hsh.key?('ff_name') && !act_hsh['ff_name'].eql?('default') && cust_fields.exclude?(act_hsh['ff_name']) }
      params[cname]['data_hash'] = filter_params[cname]['data_hash'] = filter_params['data_hash'] = params['data_hash'] = ActiveSupport::JSON.encode(parsed_response)
    end
    cache_filter_options(filter_params)
  end

  def cache_filter_opts
    return if params['cached_filter'].blank?
    cache_filter_options(params['cached_filter'])
  end

  def cache_filter_options(options)
    begin
      set_tickets_redis_key(redis_key, options.to_json, 86400)
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
    end
    @cached_filter_data = get_cached_filters
  end

  def filter_not_present?
    params[:filter_name].blank? && params[:filter_key].blank? && params[:data_hash].blank?
  end

  def handle_unsaved_view
    unless @cached_filter_data[:unsaved_view].blank?
      params[:unsaved_view] = true
      @cached_filter_data.delete(:unsaved_view)
    end
    # TODO: cache check can be removed once ember details page went live
    # with adjacent feature functionality changes moved to frontend
    return unless @cached_filter_data[:cache].eql?('true')
    params[:unsaved_view] = true
    @cached_filter_data.delete(:cache)
  end

  def cache_selected_filter
    set_tickets_redis_key(redis_key, params[:filter_name]) unless params[:filter_name].blank?
  end

  def refresh_filter_fields
    workspace_id = params[nscname]['workspace_id'] || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    common_filter_params(workspace_id)
    respond_to do |format|
      format.js do
        render :update do |page|
          page.replace_html 'filter-options', partial: 'itil/shared/common_filter_options', locals: { current_filter: @common_filter, mod: "#{@cname.pluralize}", workspace_changed: true }
        end
      end
    end
  end

  private

  def set_default_filter
    if %i(problem change release).include?(cname.to_sym)
      params[:filter] = 'all' if params[:filter].blank? && params[:query_hash].blank?
    else
      params[:filter_name] = 'all' if filter_not_present?
      # When there is no data hash sent selecting all_tickets instead of new_and_my_open
    end
  end

  def module_type
    return "change".eql?(cname) ? "itil_change" : cname
  end

  def set_cookies
    pluralized_cname = cname.pluralize
    cookies["#{pluralized_cname}_filter_name"] = @common_filter.id ? @common_filter.id : @common_filter.name
    cookies["#{pluralized_cname}_wf_order"] = @common_filter.order
    cookies["#{pluralized_cname}_wf_order_type"] = @common_filter.order_type
  end

  def set_filter_constants
    @default_columns_filter_order = Workspace.multi_workspace_mode? ? Itil.const_get("#{cname.camelize}Constants")::DEFAULT_COLUMNS_FILTER_ORDER_ESM : Itil.const_get("#{cname.camelize}Constants")::DEFAULT_COLUMNS_FILTER_ORDER
    @default_columns_filter_keys_by_token = Itil.const_get("#{cname.camelize}Constants")::DEFAULT_COLUMNS_FILTER_KEYS_BY_TOKEN
    @default_columns_filter_options = Itil.const_get("#{cname.camelize}Constants")::DEFAULT_COLUMNS_FILTER_OPTIONS
  end

  def common_filter_params(workspace_id)
    @curr_workspace ||= Account.current.workspaces_from_cache_by_display_ids[workspace_id.to_i]
    set_filter_constants
    @current_options = @common_filter.query_hash.map { |i| { i["condition"] => i["value"] } }.inject({}) { |h, e| h.merge! e }
    @filters_options = scoper_user_filters.map { |i| { id: i[:id], name: i[:name], default: false, user_id: i.accessible.user_id} }
    @show_options = show_options(@default_columns_filter_order, @default_columns_filter_keys_by_token, @default_columns_filter_options)
    @is_default_filter = (!is_num?(view_context.current_filter))
    @current_view = @common_filter.id || @common_filter.name
  end
end
