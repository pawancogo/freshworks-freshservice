# frozen_string_literal: true
module TpcrHelperMethods

  def set_failed_items_flash(items_count, msg, bulk_failed_items_hash, user=nil)
    msg_type = :notice
    failed_items = bulk_failed_items_hash.values.flatten
    if failed_items.present?
      flash[:bulk_failed_items_hash] = bulk_failed_items_hash.present? && bulk_failed_items_hash
      msg_type = :no_fade_error
    end
    flash[msg_type] = render_to_string(partial: '/helpdesk/tickets/failed_tickets_flash', formats: [:html],
                                       locals: { updated_items_count: (items_count - failed_items.length), scoper: scoper,
                                       bulk_failed_items_hash: bulk_failed_items_hash, msg: msg, user: user }).html_safe
  end

  def fetch_failed_items(failed_item_ids,item_scope,status)
      failed_items = @items.select {|item| failed_item_ids.include?(item.display_id)}
      (failed_items << item_scope.where(display_id: (failed_item_ids - failed_items.map(&:display_id))).includes(status).order("id desc")).flatten! if failed_item_ids.length > failed_items.length
      failed_items
  end

  def activities
    load_activities
    render_data(activities_response)
  end

  def load_activities
    module_name = @item.class.name.demodulize.downcase.to_sym
    @activities = FreshpipeServices::BaseService.new().from_consumer(:activity_serv, module_name, {
        object_type: module_name,
        object_id: @item.display_id,
        account_id: Account.current.id,
        since:  (@item.created_at.to_f*1000).to_i,
        before: (Time.now.utc.to_f*1000).to_i,
        start_token: params[:start_token],
        # we will need to change this logic to use !private_api once we move to Ember
        api_v2: params[:action].eql?("activities".freeze),
        private_api: private_api?,
        object: @item
      })
      raise StandardError.new("Error fetching data from hypertrail") if @activities.nil? 
      @activities
  end

  def sanitize_data(data, is_content)
    return sanitize_activities(data) if is_content
    data.each_with_object([]) do |sub_content, sub_contents|
      sub_contents << (sub_content.is_a?(Array) ? sanitize_activities(sub_content.join(', ')) : sanitize_activities(+sub_content))
    end unless data.nil?
  end

  def sanitize_activities(data)
    private_api? ? Helpdesk::HtmlSanitizer.clean(data) : RailsFullSanitizer.sanitize(data)
  end

  def view_name
    private_api? ? :private_api_v2 : :public_api_v2
  end

  def convert_quick_assign_params
    agent_field_name = (cname == 'ticket') ? 'responder_id' : 'owner_id'
    field_name = params[cname]["assign"]
    value = params[cname]["value"]
    field_name.eql?("agent_group") ? { "group_id" => value, agent_field_name => params[cname]["sub_value"] } : {field_name => value}
  end

  def retrieve_fields
    if params[:type].eql?('ticket')
      current_context.active_ticket_fields_from_cache
     elsif params[:type].eql?('change')
      current_context.change_fields_from_cache(true)
    else
      current_context.safe_send("#{params[:type]}_fields_from_cache")
    end
  end

  def api_form_fields
    form_fields = retrieve_fields
    if can_show_ws_field?
      Rails.logger.info("Show WS true")
      ws_field = Account.current.safe_send("#{params[:type]}_fields").find_by(field_type: 'default_workspace')
      form_fields.insert(0, ws_field)
    end
    if params[:type].eql?('ticket') && current_account.sections.ticket_sections.exists?
      ActiveRecord::Associations::Preloader.new(records: Array(form_fields), associations: { sections: [:section_picklist_mappings, :section_fields] }).call
    end
    form_fields = form_fields.concat(current_context.change_planning_fields_from_cache) if params[:type].eql?('change')
    options = { view: view_name, root: "#{params[:type]}_fields".to_sym, array_format: params[:array_format], module: params[:type] }
    ActiveRecord::Associations::Preloader.new(records: Array(form_fields), associations: :ws_field_mappings).call
    options.merge!({ unescape_html: ember_source? }) unless params[:type].eql?('ticket')
    options[:workspace] = Workspace.current
    render_view(Itil::ApiFormFieldBlueprint, form_fields, 200, options) and return unless params[:type].eql?('ticket')
    if private_api?
      options[:meta] = {
        max_email_count: TicketConstants.max_email_count,
        visible_type_field: Helpdesk::TicketField.is_type_visible?(current_account)
      }
    end
    render_view(::Ticket::TicketFieldBlueprint, form_fields, 200, options)
  end

  def activities_response
    {
      activities: @activities.map do |activity|
        next if activity[:content].blank?
        {
          actor: {
            id: activity[:actor][:id],
            name: activity[:actor][:name],
            original_id: activity[:actor][:original_id],
            original_name: activity[:actor][:original_name],
            is_agent: User.find_by(id: activity[:actor][:id].to_i)&.agent?
          }.delete_if { |_key, value| value.blank? },
          content: sanitize_data(activity[:content], true),
          sub_contents: sanitize_data(activity[:sub_contents], false),
          created_at: activity[:created_at]
        }
      end.reject { |activity_| activity_.nil? }
    }.tap do |hsh|
      next unless @activities.present? && @activities.last[:start_token].present?
      hsh[:next_page_url] = "#{request.protocol}#{request.host_with_port}/api/v2/#{cname.pluralize}/#{@item.display_id}/activities?start_token=#{@activities.last[:start_token]}"
    end
  end

  def api_association_fields
    @response_data = build_association_fields
    render '/response', status: :ok
  end

  private

  def build_association_fields
    api_assocition_all_fields = fetch_association_fields.dup
    api_assocition_all_fields.merge!(cmdb_fields) if current_account.ham_enabled?
    api_assocition_all_fields.each_with_object({}) do |(k, v), hsh|
      hsh[k] = v.map do |field|
        { name: field[:name], field_type: field[:field_type], label: CustomTranslate.by_strategy("#{cname}_fields.association_fields.#{field[:name]}"), default_field: true, choices: fetch_choices(field[:name]) }
      end
    end
  end

  def cmdb_fields
    if current_account.itam_powered_from_device42?
      fetch_association_inventory_and_services_fields
    else
      fetch_association_asset_fields
    end
  end

  # Overrided in controllers
  def fetch_association_fields
    {}
  end

  # Overrided in controllers
  def fetch_association_asset_fields
    {}
  end

  def fetch_choices(field)
    case field
    when associated_asset_field_type
      Account.current.ci_types.find_from_cache(:all).map { |type| { id: type.id, value: type.label } }
    when impacted_service_field_type
      Account.current.ci_types.services.visible_subtree.map { |type| { id: type.id, value: type.label } }
    when 'catalog_category_ids'
      categories = Account.current.catalog_categories
      translation_contexts = Catalog::Category.preload_category_translations(categories)
      categories.map { |category| { id: category.id, value: category.translated_name(category_context: translation_contexts[category.workspace_id]) } }
    when requester_department_field_type
      Account.current.department_search_enabled? ? [] : Itil::DepartmentBlueprint.render_as_hash(Account.current.departments, view: :choices)
    when 'workspace_state'
      WorkspaceStrategies::Helpers::Ticket.fetch('allowed_workspace_states').map { |state| { id: state, value: CustomTranslate.by_strategy("itil.workspace.state.#{Workspace::WORKSPACE_STATE.key(state).to_s}") } }
    when 'associated_itam_category'
      itam_category_choices
    when 'associated_itam_device_types'
      Itam::Constants::DEVICE_TYPES
    when 'associated_itam_device_virtualsubtypes'
      Itam::Constants::DEVICE_VIRTUAL_SUBTYPES
    else
      []
    end
  end

  def itam_category_choices
    itam_category_field_choices = []
    ItamAdvancedFilterConstants::ASSOCIATED_ITAM_CATEGORY_FIELDS.each do |category, nested_selection_fields|
      nested_selection_field_choices = []
      nested_selection_fields.each do |field|
        nested_selection_field_choices << { name: field[:name], field_type: field[:field_type], label: I18n.t("itam_advanced_filter.#{field[:name]}"), default_field: true, choices: fetch_choices(field[:name]) }
      end
      itam_category_field_choices << { value: category.to_s, label: I18n.t("itam_advanced_filter.#{category.to_s}"), nested_selection_fields: nested_selection_field_choices }
    end
    itam_category_field_choices
  end

  def freshchat_request?
    request.env['HTTP_USER_AGENT'].eql?('freshchat-freshservice')
  end

  def can_show_ws_field?
    Rails.logger.info("freshchat_request: #{!freshchat_request?}")
    Workspace.multi_workspace_mode? && !freshchat_request?
  end
end
