module Bot::TicketMethods

  include Support::Tickets::NewMethods
  include Support::Tickets::CreateMethods
  include SupportSortFilterUtil

  def get_ticket(load = true)
    @ticket = (load ? ticket_scoper.includes(notes: [:attachments_sharable, :user, :schema_less_note, :note_body, :attachments]) : ticket_scoper).first
    @ticket || error_response(:record_not_found, :not_found)
  end

  def ticket_scoper
    current_account.tickets.exclude_archived_ws.visible.where(display_id: params[:id])
  end

  def load_tickets
    filter_users_list
    @requested_by = current_requested_by.to_i
    date_added_ticket_scope = (params[:start_date].blank? or params[:end_date].blank?) ?
      ticket_scope : ticket_scope.created_at_inside(params[:start_date], params[:end_date])
    tickets = ::Ticket::TicketsFilter.filter_records(current_filter, current_user, date_added_ticket_scope).from_non_archived_workspaces.from_portal_workspaces
    @tickets_workspaces = tickets.distinct.pluck(:workspace_id)
    tickets.includes([:ticket_status, :responder, :requester, :ticket_body])
           .order(current_order)
           .paginate(page: params[:page], per_page: params[:wf_per_page] || 10)
  end

  def ticket_scope
    if all_dept_tickets?
      temp_scope = fetch_requester_tickets(@department_name_id_map.keys) if @department_name_id_map
    elsif dept_tickets?
      temp_scope = fetch_requester_tickets(@requested_by)
    else
      temp_scope = current_user.tickets
      return temp_scope unless Thread.current[:original_user_rec]
    end
    if Account.current.secret_groups_enabled?
      original_user = Thread.current[:original_user_rec]
      unaccessible_user_or_agent_group_ids = User.current.unaccessible_group_ids_for_user_or_agent
      unaccessible_user_or_agent_group_ids.insert(0, 0) if unaccessible_user_or_agent_group_ids.blank?
      if original_user.present?
        unaccessible_group_ids = original_user.unaccessible_group_ids_to_user
        unaccessible_group_ids.insert(0, 0) if unaccessible_group_ids.blank?
        temp_scope = temp_scope.where(['(group_id NOT IN (?) OR group_id is NULL) AND (group_id is NULL OR requester_id = ? OR group_id NOT IN (?))', unaccessible_group_ids, User.current.id, unaccessible_user_or_agent_group_ids])
      else
        temp_scope = temp_scope.where(["requester_id = ? OR group_id NOT IN (?) OR group_id is NULL", current_user.id, unaccessible_user_or_agent_group_ids])
      end
    end
    temp_scope
  end

  def close_ticket
    @ticket.update(status: ::Ticket::TicketField::TicketStatus::CLOSED)
  end

  # Add People Methods
  def add_people_service
    @_add_people_service ||= Support::Tickets::AddPeopleService.new(ticket: @ticket, params: params)
  end

  def dropped_emails
    @_dropped_emails ||= add_people_service.dropped_emails
  end

  def removed_emails
    add_people_service.removed_emails
  end

  def added_emails
    add_people_service.added_emails
  end

  def sharer_emails_added
    add_people_service.added_sharers
  end

  def add_cc
    add_people_service.call
  end
  # Add People Methods
  private

    def ticket_section_data_hash
      sections = current_account.ticket_sections.includes(:section_fields, :section_picklist_mappings)
      section_data_hash(sections, current_account)
    end

  def current_wf_order_type
    @current_wf_order_type ||= set_cookie :wf_order_type, ::Ticket::TicketsFilter::DEFAULT_PORTAL_SORT_ORDER
  end

  def current_order
    visible_fields.include?(current_wf_order.to_s) && correct_order_type? ? "#{current_wf_order} #{current_wf_order_type}" : "#{::Ticket::TicketsFilter::DEFAULT_PORTAL_SORT} #{::Ticket::TicketsFilter::DEFAULT_PORTAL_SORT_ORDER}"
  end

  def correct_order_type?
    ::Ticket::TicketsFilter::SORT_ORDER_FIELDS_BY_KEY.keys.include?(current_wf_order_type)
  end

  def all_dept_tickets?
    @requested_by == ::Ticket::TicketsFilter::REQUESTED_BY_ALL && @department_name_id_map.present?
  end

  def dept_tickets?
    @department_name_id_map.present? && @requested_by != ::Ticket::TicketsFilter::REQUESTED_BY_ME &&
        @requested_by != ::Ticket::TicketsFilter::REQUESTED_BY_ALL && (@department_name_id_map.include? @requested_by)
  end

  def fetch_requester_tickets(department_ids)
    current_account.tickets.where("#{TicketConstants::DEPARTMENT_ID_COLUMN} in (?)", department_ids)
  end

  def filter_users_list
    @department_name_id_map ||= current_user.departments.select("itil_departments.id, itil_departments.name").each_with_object({}) { |user, hash| hash[user.id] = user.name } if current_user.department_head?
  end

  def current_filter
    @current_filter ||= set_cookie :wf_filter, "open_or_pending"
  end

  def current_requested_by
    session[:requested_by] = params[:requested_by].presence || session[:requested_by].presence || 0
  end

  def get_ci_fields
    if current_user && current_account.features_included?(:cmdb) && Helpdesk::TicketField.is_attach_ci_visible?(current_account)
      @current_user.config_items.active.as_json(root: false, tailored_json: true, only: [:id, :name])
    end
  end

end
