# frozen_string_literal: true
module PersonalisedColumnsViewConcern
  extend ActiveSupport::Concern

  include Itil::LookupMethods

  # Add Ticket module here when required.
  ADJACENT_ITEMS_SUPPORTED_MODULES = %w(change problem release)

  def filtered_index
    index=0
    fetch_all_fields.sort_by! do |ele| 
      [(ele[:position]||ele[:selected_child_position])?  0 : (index += 1), (ele[:position]||ele[:selected_child_position])]
    end if params[:list_headers]
    scoped_items = fetch_data_for_table_ui
    transform_custom_fields = @selected_columns.any? { |k, _v| k.to_s.ends_with?("_#{Account.current.id}") }
    transform_ms_fields = params[:preload_association] && params[:preload_association].include?(:multi_select_values)
    custom_translate = !cname.eql?('ticket')
    load_lookup_data if cname.eql?('ticket') || cname.eql?('change')
    # @items.offset would not be present when tickets are queried from search, instead it is dynamically calculated in calc_tickets_offset method in EsFilter class
    build_response_meta({transform_custom_fields: transform_custom_fields, transform_ms_fields: transform_ms_fields, custom_translate: custom_translate})
    set_failed_response(scoped_items)
    render '/response'
  end

  def build_response_meta(options = {})
    @response_data = { data: blue_print.render_as_hash(@items, view: :table_ui_skeleton, select_fields: select_fields, transform_custom_fields: options[:transform_custom_fields], transform_ms_fields: options[:transform_ms_fields], custom_translate: options[:custom_translate]), cname: cname }
    add_list_headers
    pagy_obj = defined?(@pagy) ? @pagy : @es_filter_obj
    @response_data[:offset] = pagy_obj.offset
    @response_data[:has_next] = pagy_obj.next.present? if Account.current.workload_management_enabled?
    @response_data[:updated_at] = @personalised_columns_view.updated_at.to_i if @personalised_columns_view.present?
  end

  def add_list_headers
    return unless params[:list_headers]
    @response_data[:headers] = PersonalisedColumnsViewBlueprint.render_as_hash(@header_fields, view: :table_ui_headers)
  end

  private

  def select_fields
    (Account.current.workload_management_enabled? && params[:filter_name].eql?('wlm')) ? %i(subject planned_start_date planned_end_date planned_effort due_by created_at_date updated_at) : @selected_columns.keys
  end

  def load_lookup_data(lookup_hsh = {})
    Account.current.memoize_results("@load_#{cname}_lookup_data") do
      mod_fields = safe_send("ws_#{cname}_lookup_fields")
      return {} if mod_fields.blank?
      datasource_map = {}
      values = []
      custom_lookup_ids = mod_fields.each_with_object({})  { |field, bo_id_hash| bo_id_hash[field.bo_id] = [field.data_source] if Account.current.custom_lookup_supported_for?(cname) && field.bo_lookup? }
      LookupFields::Constants::DATA_SOURCES_BY_CLS.merge(custom_lookup_ids).each do |cls, sources|
        all_lookup_fields = mod_fields.map { |field| field.prefered_ff_col if sources.include?(field.data_source) }.compact
        next if all_lookup_fields.empty?
        values = lookup_source_data(all_lookup_fields).flatten.compact.uniq
        datasource_map[cls] ||= []
        datasource_map[cls].concat(values)
      end
      resolve_datasource_values(datasource_map, lookup_hsh)
      RequestStore.store["#{cname}_lookup_meta_data"] = lookup_hsh
    end
  end

  def lookup_source_data(all_lookup_fields)
    if @items.present?
      @items.collect { |item| item.all_lookup_field_data&.slice(*all_lookup_fields)&.values }
    elsif @item.present?
      @item.all_lookup_field_data&.slice(*all_lookup_fields)&.values
    else
      []
    end
  end

  def load_personalised_columns
    Rails.logger.info "PersonalisedColumnsViewConcern :: inside load_personalised_columns :: current_user :: #{current_user.inspect} :: cname :: #{cname.inspect} :: current_context :: #{current_context.inspect} ::  personalised_columns_view :: #{current_user.safe_send("#{cname}_personalised_columns_view").in_workspace(current_context).first.inspect}"
    @personalised_columns_view = current_user.safe_send("#{cname}_personalised_columns_view").in_workspace(current_context).first
  end

  def fetch_all_fields
    @header_fields = []
    module_specific_fields = safe_send("fetch_#{cname}_fields") if cname.eql?("ticket")
    Rails.logger.info " PersonalisedColumnsViewConcern :: fetch_all_fields :: personalised_columns_view :: #{@personalised_columns_view.inspect}"
    @selected_columns = @personalised_columns_view.present? ? @personalised_columns_view.data_set["columns"].symbolize_keys! : {}
    @frozen_columns = @personalised_columns_view.present? ? @personalised_columns_view.data_set['frozen_columns'] : nil
    @header_fields.concat(fetch_table_default_fields)
    @header_fields.concat(module_specific_fields) if module_specific_fields
    Rails.logger.info " PersonalisedColumnsViewConcern :: fetch_all_fields :: header_fields :: before fetch_position_and_selected ::#{@header_fields.inspect}"
    fetch_position_and_selected if @personalised_columns_view
    Rails.logger.info " PersonalisedColumnsViewConcern :: fetch_all_fields :: header_fields :: after fetch_position_and_selected ::#{@header_fields.inspect}"
    @header_fields.concat(fetch_category_fields) if current_account.features_included?(:default_category)
    @header_fields += fetch_cust_fields
  end

  def fetch_cust_fields
    table_custom_fields.each_with_object([]) do |field,res|
      position =  @selected_columns[field.name.to_sym]
      h = { name: field.name, label: field.label, selected: !!position, position: position, field_type: field.field_type, custom: true, frozen: frozen?(field.name) }
      if ember_view?
        h[:key] = "custom_fields.#{field.field_display_name}"
        h[:name] = "cf_#{field.field_display_name}"
        if field.all_multi_select_field?
          h[:association] = [:multi_select_values]
        elsif field.lookup_field? && cname.eql?('ticket')
          h[:association] = [:ticket_additional_data]
        end
      end
      add_sort_attributes(h, field) if sortable_custom_field_type?(field)
      h[:date_only] = true if cname.eql?("ticket") && field.field_type.to_sym == :custom_date && field.date_only?
      field.nested_field? && field.safe_send(cust_nested_fields).each do |nf|
        h[:nested] ||= []
        position =  @selected_columns[nf.name.to_sym]
        selected = !!position
        h[:selected_child_position] = position if selected
        nf_hash = { name: nf.name, label: (nf.label ? CustomTranslate.unescaped_label(nf.label) : nf.label), selected: selected, position: position, frozen: frozen?(nf.name) }
        add_sort_attributes(nf_hash, nf) if sortable_custom_field_type?(nf)
        if ember_view?
          nf_hash[:key] =  "custom_fields.#{nf.field_display_name}"
          nf_hash[:name] = "cf_#{nf.field_display_name}"
        end
        h[:nested] << nf_hash
      end
      res << h
    end
  end

  # Common for TPCR. Overrided in module controllers
  def sortable_custom_field_type?(field)
    false
  end

  def add_sort_attributes(hsh, field)
    hsh[:is_sortable], hsh[:sort_key] = true, (field.field_type.eql?('custom_lookup') ? field.prefered_ff_col.sub('bigint', 'string') : (field.column_name || field.prefered_ff_col))
  end

  def fetch_position_and_selected
    @header_fields.map! do |column|
      position = @selected_columns[column[:name]]
      column[:position]  = position
      column[:selected] =  (column[:fixed] || !!position)
      column[:frozen] = frozen?(column[:name])
      column
    end
  end

  def category_fields
    ::Ticket::ApiTicketConstants::CATEGORY_FIELDS
  end

  def fetch_category_fields
    [category_fields.each_with_object({}) do |field, res|
      position = @selected_columns[field[:name]]
      if field[:name] == :category
        category_hash = { name: field[:name], label: field[:label], selected: !!position, position: position, frozen: frozen?(field[:name]) }
        add_category_sort_attributes(category_hash, field)
        if ember_view?
          category_hash[:key] = field[:name]
          category_hash[:default] = field[:default]
        end
        res.merge!(category_hash)
        next
      end
       res[:nested] ||= []
       res[:selected_child_position] = position if position
       if ember_view?
        label = Current.api_translate? ? I18n.t("ticket_fields.form_fields.#{field[:label].underscore.parameterize('_').downcase}") : field[:label]
       else
        label = I18n.t(field[:label])
       end
       nf_hash = {name: field[:name], label: label, selected: !!position, position: position, frozen: frozen?(field[:name])}
       nf_hash[:key] = field[:name] if ember_view?
       add_category_sort_attributes(nf_hash, nf_hash)
       res[:nested] << nf_hash
    end]
  end

  # Overrided in module controllers
  def add_category_sort_attributes(hsh, field)
  end

  def fetch_data_for_table_ui
    @selected_columns ||= @personalised_columns_view.data_set['columns'].symbolize_keys! if @personalised_columns_view
    params[:select_fields], params[:preload_association] = [], []
    if ember_view?
      @selected_columns.blank? ? load_default_columns_for_ember : load_customised_columns_for_ember
      params[:search_preload_models] = get_search_preload_association if fetch_from_es?
    else
      @selected_columns.blank? ? load_default_columns : load_customised_columns
      params[:preload_association].flatten!
      params[:preload_association].uniq!
      params[:select_only] = tickets_column_list if cname.eql?('ticket')
      params[:search_preload_models] = params[:preload_association] + load_association if fetch_from_es?
    end
    params[:filter_name] ||= filter_name
    accessible_items = fetch_tickets
    accessible_items = accessible_items.includes(:schema_less_ticket) if cname.eql?('ticket') && ((Account.current.workload_management_enabled? && params[:filter_name].eql?('wlm')) || (!params[:filter_name].eql?('archived_tickets')))
    unless itil_preload?
      itil_preload = if cname.eql?('change')
        [:additional_data, :multi_select_values, :custom_field]
      else
        [:additional_data, :custom_field]
      end
      accessible_items = accessible_items.includes(itil_preload) unless cname.eql?('ticket')
    end
    # preload for other modules (itil)
    accessible_items = accessible_items.preload(load_association) unless cname.eql?('ticket')
    params[:pagy] = true
    items = fetch_matching_tickets(accessible_items, filter_type)
    return if search_service_error?
    if count_only?
      # fetch from es method just check if the data hash contains the tag filter
      items = items.distinct if Account.current.ticket_count_from_db? && fetch_from_es?
      return items.size
    end
    # when fetched from ES, items will be of Array type and in other cases of Active Record type
    (fetch_from_es? && items.is_a?(Array)) ? (@items = items) : (@pagy, @items = pagy_countless(items, page: ((page < 1) ? 1 : page), items: per_page))
    # if given page is greater than last page, repaginate and return page 1
    unless ember_view?
      if !@items[0] && !params[:page].nil? && params[:page] != '1'
        if fetch_from_es? && items.is_a?(Array)
          params[:page] = '1'
          @items = fetch_matching_tickets(accessible_items, filter_type)
        else
          @pagy, @items = pagy_countless(items, page: 1, items: per_page)
        end
      end
    end
    accessible_items
  end

  def get_search_preload_association
    preload_associations = [{ flexifield: { flexifield_def: { flexifield_def_entries: :ticket_field }}}, { flexifield: :flexifield_def }, :flexifield, :ticket_states, :multi_select_values, :schema_less_ticket, :task_dependency]
    preload_associations |= [:ticket_additional_data, :non_filterable_data] # todo: Naren - load based on columns choosed.
    if params[:include]
      preload_associations << :responder_fetch_selected_only if params[:include].include?('responder')
      preload_associations << [:requester_only_fetch_name, { requester_only_fetch_name: :avatar }, { requester_only_fetch_name: :location }] if params[:include].include?('requester')
      preload_associations << :xla_detail if params[:include].include?('xla_score') && Account.current.itsm_ticket_xla_policy?
      (params[:include] - %w(stats requester responder skill xla_score)).each { |assoc| preload_associations << assoc.to_sym }
      preload_associations << { schema_less_ticket: :created_by_details } if Account.current.created_by_field?
    end
    preload_associations
  end

  # Common for TPCR. Overrided in module controllers
  def search_service_error?
    false
  end

  def load_customised_columns
    @selected_columns.each do |key,_|
      key_val = customized_columns[key]
      if key_val
        key_name = customized_columns[key][:column]
        assoc = customized_columns[key][:assoc]
        params[:select_fields] << key_name
        params[:preload_association] << assoc if assoc
      else
        params[:select_fields] << key
        params[:preload_association] << custom_ticket_field_association(key) if cname.eql?('ticket')
      end
    end
  end

  def load_default_columns
    @selected_columns = default_columns
    params[:select_fields],params[:preload_association] =[],[]
    @selected_columns.values.each{|column_assoc|
      params[:select_fields] << column_assoc[0]
      assoc = column_assoc[1]
    params[:preload_association] << assoc if assoc}
  end

  def load_default_columns_for_ember
    @selected_columns = default_columns
    params[:select_fields] = @selected_columns.values
  end

  def load_customised_columns_for_ember
    @selected_columns.each do |key, _|
      key_val = customized_columns[key]
      if key_val
        key_name = customized_columns[key]
        params[:select_fields] << key_name
      else
        params[:select_fields] << key
      end
    end
  end

  def validate_sync
    return if (params[:list_headers] || @personalised_columns_view.nil?)
    params[:list_headers] = true unless @personalised_columns_view.updated_at.to_i.eql?(params[:updated_at])
  end

  def format_fields(arr_hash)
    table_ui_fields = ember_view? ? ::Ticket::ApiTicketConstants::TABLE_UI_FIELDS : ApiConstants::TABLE_UI_FIELDS
    arr_hash.map { |c| c.select { |key, _| table_ui_fields.include?(key) } }
  end

  def selected? column
    @selected_columns.has_key?(column)
  end

  def frozen?(column)
    @frozen_columns.nil? ? false : @frozen_columns.include?(column.to_s)
  end

  def count_only?
    params[:only].eql?('count')
  end

  def ember_view?
    # Override in required controllers
    false
  end

  # defined for PCR modules
  def fetch_from_es?
    false
  end

  # defined for PCR modules
  def fetch_matching_tickets(tickets_list, filter)
    tickets_list.filter_records(params: params, filter: filter)
  end

  def ticket_lookup_fields
    Account.current.all_ticket_lookup_fields.values.select { |field| @selected_columns.include?(field.name.to_sym) }
  end

  def ws_ticket_lookup_fields
    workspace_id = show? ? @item.workspace_id : current_context.display_id
    Workspace.current_workspace(workspace_id).all_ws_ticket_lookup_fields(exclude_archived: false, workspace_id: workspace_id).values.select { |field| @selected_columns.include?(field.name.to_sym) }
  end

  def change_lookup_fields
    Account.current.all_change_lookup_fields.values.select { |field| @selected_columns.include?(field.name.to_sym) }
  end

  def ws_change_lookup_fields
    workspace_id = current_context.display_id
    Workspace.current_workspace(workspace_id).all_ws_change_lookup_fields(workspace_id: workspace_id).values.select { |field| @selected_columns.include?(field.name.to_sym) }
  end

  def fetch_tickets
    return current_account.safe_send(table_name) if ocs_responder_group_view? || shared_with_me?
    current_account.safe_send(table_name).permissible(current_user)
  end

  def shared_with_me?
    cname.eql?('ticket') && params[:filter_name].eql?(Ticket::TicketsFilter::SHARED_WITH_ME_FILTER)
  end

  # For OCS "can_respond_to" view of tickets, skipping the existing privileges on tickets
  def ocs_responder_group_view?
    cname.eql?('ticket') &&
    params[:filter_name].eql?('can_respond_to') &&
    current_account.oncall_scheduling_enabled?
  end

  def ticket_filters_v2?
    cname.eql?('ticket') && self.class.eql?(Ticket::TicketsController) && ember_source?
  end

  # Common for PCR. Overrided in module controllers
  def filters_v2?
    false
  end

  # Used by controllers that includes PersonalisedColumnsViewConcern for List views.
  # Used by adjacent items navigation in details view flow in FE.
  def adjacent_items_only?
    return @adjacent_items_only if defined?(@adjacent_items_only)
    @adjacent_items_only = ADJACENT_ITEMS_SUPPORTED_MODULES.include?(cname) && params[:only].eql?('adjacent_items')
  end

  def itil_preload?
    cname.eql?('onboarding_request') || cname.eql?('offboarding_request') || adjacent_items_only?
  end
end
