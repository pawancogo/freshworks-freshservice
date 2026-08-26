# frozen_string_literal: true
module Ticket::TicketPrivateApiMethods
  include ApplicationHelper

  def private_show
    options = { view: :private_api_show, root: :ticket, include: @include_validation.include_array, force_auth: !check_force_authenticated_redis_key?(@item), type_cast_num_to_str: ember_source? }
    options[:include_ri_attachments] = is_native_mobile?
    options[:request_host] = current_portal.host
    options[:include_ri_attachments] = false if (@include_validation.include_array || []).include?('ticket_attachments')
    options.merge!(alert_notification_status: snooze_alert_redis_value) if valid_alert?
    options[:ticket_user_preferences] = ticket_user_preferences
    @response_data = blue_print.render_as_hash(@item, options).merge!(similar_ticket_meta)
    render_data(@response_data, status: 200)
  end

  def ticket_user_preferences
    return { reply_translation_toggle_disabled: false } unless
      Account.current&.ai_copilot_translation_ux_improvements? && User.current

    disabled_ids = Array(@item.reply_translation_disabled_user_ids).map(&:to_i)
    { reply_translation_toggle_disabled: disabled_ids.include?(User.current.id.to_i) }
  end

  def similar_ticket_meta
    return {} unless @include_validation.include_array&.include?('similar_ticket_meta') && Account.current.similar_ticket_suggester_enabled?
    {
      meta: Ticket::ResolvedSimilarTicketsService.new(ticket: @item).similar_ticket_meta
    }
  end

  def tabs
    begin
      tabs = only_shared_ticket_access? ? ['requested_items'] : %w(requested_items related_tickets associations approvals tasks)
      tabs << 'impacted_services' if show_impacted_services?
      tabs << (current_account.itam_powered_from_device42? ? 'inventory_and_services' : 'assets')
      tabs.each do |tab|
        send("fetch_#{tab}_count")
      end
      @response_data = generate_tab_data
      render '/response'
    rescue => e
      NewRelic::Agent.notice_error(e, {
        metric: 'Fetching Tabs',
        description: "Private api to fetch tab data for ticket with display id: #{@item.display_id}"
      })
      render_base_error(:internal_error, 500, {message: 'Error while generating tabs'})
    end
  end

  def child_tickets_count
    child_ticket = {}
    total_child_ticket = @item.minor_tickets.exclude_archived_ws
    child_ticket.merge!(incident: total_child_ticket.where(ticket_type: "Incident").size)
    child_ticket.merge!(major_incident: total_child_ticket.where(ticket_type: "Major Incident").size)
    child_ticket.merge!(service_request: total_child_ticket.where(ticket_type: "Service Request").size)
    @response_data = child_ticket
    render '/response'
  end

  private

  def fetch_related_tickets_count
    # 0 - No parent or child tickets yet
    # 1 - It's a child ticket, so should show parent ticket
    # 2 - It's a parent ticket, so should show child ticket
    if @item.orphan_ticket?
      @ticket_hierarchy = 0
      @ticket_related_count = 0
    elsif @item.minor_ticket?
      @ticket_hierarchy = 1
      @ticket_related_count = ((current_account.features_included?(:employee_onboarding) && @item.onboarding?) || @item.offboarding?) ? (1 + @item.successor_tickets_mappings.count + @item.predecessor_tickets_mappings.count) : 1
      @successor_tickets_count = @item.successor_tickets.size
      @archived_successor_tickets_count = @item.successor_archived_tickets.size if current_account.ticket_archival?
    else # @item.major_ticket?
      @ticket_hierarchy = 2
      @ticket_related_count = fetch_child_tickets_count
      @successor_tickets_count = @item.successor_tickets.exclude_archived_ws.size
      @ticket_minor_tickets_count = @item.minor_tickets.exclude_archived_ws.size
      if current_account.ticket_archival?
        @ticket_minor_archived_tickets_count = @item.minor_archived_tickets.exclude_archived_ws.size
        @archived_successor_tickets_count = @item.successor_archived_tickets.exclude_archived_ws.size
      end
    end
  end

  def fetch_child_tickets_count
    @item.minor_tickets.exclude_archived_ws.count + @item.minor_archived_tickets.exclude_archived_ws.count
  end

  def fetch_associations_count
    return unless(current_account.features_included?(:purchase_order) && @item.service_request?) || current_account.features_included?(:itil_modules) || (current_account.features_included?(:project) && !@item.service_request?) || is_freshrelease_enabled ||
      (Account.current.journeys_enabled?)
    @associations_count = get_ticket_association_count
  end

  def get_ticket_association_count
    assoc_count = 0
    @assoc_modules = []
    associations = (current_account.features_included?(:itil_modules) && check_ba_access) ? [:problem_id, :change_id, :change_cause_id] : []
    associations << :journey_request_id if Account.current.journeys_enabled?
    associations << :project_id if current_account.features_included?(:project)
    associations.each do |assoc_attr|
      # list_changes, list_change_causes, list_problems, list_projects, list_journey_requests
      assoc_name = assoc_attr.to_s.chomp('_id')
      next if assoc_name.eql?('problem') && @item.service_request?
      assoc_items = @item.safe_send("list_#{assoc_name.to_s.pluralize}")
      (@assoc_modules << assoc_name) && (assoc_count += Array(assoc_items).size) if assoc_items.present?
    end
    assoc_count += associated_freshrelease_item_count(@item.display_id, integrable_class(@item)) if is_freshrelease_enabled
    assoc_count += @item.purchase_orders.exclude_archived_ws.size if current_account.features_included?(:purchase_order) && @item.service_request?
    return assoc_count
  end

  # changing helpdesk ticket model to archive DB model as integratable type will be helpdesk ticket
  def integrable_class(item)
    @item.is_a?(Helpdesk::Archived::Ticket) ? TicketConstants::HELPDESK_TICKET_MODEL : @item.class.name
  end

  def fetch_approvals_count
    return if !@item.service_request?
    @approvals_count = Account.current.approvals_writes_to_service? ? new_approvals_count : old_approvals_count
  end

  def old_approvals_count
    @item.approvals.size
  end

  def new_approvals_count
    req_body = {
      scopes: [
        {
          name: 'approvals_by_approvable',
          arguments: {
            approvable_id: @item.id,
            approvable_type: @item.is_a?(Helpdesk::Archived::Ticket) ? TicketConstants::ARCHIVED_TICKET_MODEL : @item.class.to_s
          }
        }
      ]
    }
    result = ::Approval::ApprovalActionService.call(params: req_body, action: :approvals_count_by_scope)
    result.success? ? result.response[:count] : 0
  end

  def fetch_tasks_count
    @tasks_count = @item.itil_tasks.exclude_archived_ws.size
  end

  def fetch_assets_count
    return unless current_account.features_included?(:cmdb) && check_ba_access
    @assets_count = @item.config_items.exclude_archived_ws.size
    @assets_count += @item.applications.exclude_archived_ws.size || 0 if @item.respond_to?(:applications)
    @assets_count += @item.loaned_assets.exclude_archived_ws.count if @item.loaner_service_request?
  end

  def fetch_inventory_and_services_count
    return unless current_account.ham_enabled? && check_ba_access
    requestable = @item.loaner_service_request? ? @item.requested_catalog_items.first : @item
    @inventory_and_services_count = requestable.cmdb_requests.size
  end

  def check_ba_access
    return true unless current_user.business_agent?
    @item.workspace&.business_workspace?
  end

  def only_shared_ticket_access?
    !current_user.has_ticket_permission?(@item) && @item.sharer_access?(current_user)
  end

  def fetch_requested_items_count
    return unless @item.service_request?
    @requested_items_count = @item.requested_catalog_items.size
  end

  def fetch_impacted_services_count
    @impacted_services_count = @item.cmdb_impacted_services.size
  end

  def generate_tab_data
    data = []
    data << { name: 'requested_items', count: @requested_items_count || 0 } if @item.service_request?
    return data if only_shared_ticket_access?
    data << related_tickets_data if related_tickets_needed?
    data << { name: 'tasks', count: @tasks_count }
    data << { name: 'assets', count: @assets_count } if @assets_count
    data << { name: 'inventory_and_services', count: @inventory_and_services_count } if @inventory_and_services_count
    data << { name: 'associations', count: @associations_count, associated_modules: @assoc_modules } if @associations_count
    data << { name: 'impacted_services', count: @impacted_services_count || 0 } if show_impacted_services?
    data << { name: 'approvals', count: @approvals_count || 0 } if @item.service_request?
    data << { name: 'responders'} if  current_user.privilege?(:notify_oncall_responders, @item) && current_account.features_included?(:oncall_scheduling) && @item.oncall_ticket_type?
    data << { name: 'activity' }
    data << { name: 'resolution_notes' }
    data
  end

  def related_tickets_data
    data = { name: 'related_tickets', hierarchy: @ticket_hierarchy, count: @ticket_related_count }
    data['archived_child_tickets_count'] = @ticket_minor_archived_tickets_count if @ticket_minor_archived_tickets_count
    data['child_tickets_count'] = @ticket_minor_tickets_count if @ticket_minor_tickets_count
    data['archived_successor_tickets_count'] = @archived_successor_tickets_count if @archived_successor_tickets_count
    data['successor_tickets_count'] = @successor_tickets_count
    data
  end

  def related_tickets_needed?
    return false unless current_account.features_included?(:related_tickets)
    return true if @item.visible? || ( @item.service_request? && @ticket_related_count.to_i > 0 )
    return false
  end

  def snooze_alert_redis_key
    Itil::RedisKeys::SNOOZE_ALERT_NOTIFICATIONS % { account_id: current_account.id, ticket_id: @item.id }
  end

  def snooze_alert_redis_value
    $redis_alerts.get(snooze_alert_redis_key) ? 0 : 1
  end

  def show_impacted_services?
    current_account.features_included?(:cmdb) && (@item.incident? || @item.major_incident?) && !current_account.itam_powered_from_device42?
  end
end
