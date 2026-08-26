# frozen_string_literal: true

module Support
  class TicketList
    def initialize(params)
      @args = params
      @dept_id = @args[:requested_by].try(:to_i) || ::Ticket::TicketsFilter::REQUESTED_BY_ME
      @department_map = @args[:department_map]
      @workspace_map = @args[:workspace_map]
    end

    def perform
      response = { list: ticket_list.paginate(page_params) }
      response.merge(tickets_workspaces: workspaces_list)
    end

    private

    def workspaces_list
      # If it is an OLD MSP Account, it will ONLY have 1 workspace.
      return [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] if old_msp_and_flag_account?
      ticket_list.map(&:workspace_id).uniq
    end

    def old_msp_and_flag_account?
      Account.current.mee_secret_groups_index_optimization? && Account.current.msp_account?
    end

    def ticket_scope
      if @args[:start_date] and @args[:end_date]
        scoper.created_at_inside(@args[:start_date], @args[:end_date])
      else
        scoper
      end
    end

    def scoper
      if all_dept_tickets?
        temp_scope = department_tickets(@department_map.keys)
      elsif dept_tickets?
        temp_scope = department_tickets(@dept_id)
      elsif all_workspace_tickets?
        temp_scope = workspace_tickets(@workspace_map.keys)
      else
        temp_scope = User.current.tickets
        return temp_scope unless Thread.current[:original_user_rec]
      end
      if Account.current.secret_groups_enabled?
        original_user = Thread.current[:original_user_rec]
        temp_scope = apply_secret_groups_index_optimization(temp_scope)
        unaccessible_user_or_agent_group_ids = User.current.unaccessible_group_ids_for_user_or_agent
        unaccessible_user_or_agent_group_ids.insert(0, 0) if unaccessible_user_or_agent_group_ids.blank?
        if original_user.present?
          unaccessible_group_ids = original_user.unaccessible_group_ids_to_user
          unaccessible_group_ids.insert(0, 0) if unaccessible_group_ids.blank?
          temp_scope = temp_scope.where(['(group_id NOT IN (?) OR group_id is NULL) AND (group_id is NULL OR requester_id = ? OR group_id NOT IN (?))', unaccessible_group_ids, User.current.id, unaccessible_user_or_agent_group_ids])
        else
          temp_scope = temp_scope.where(['group_id is NULL OR requester_id = ? OR group_id NOT IN (?)', User.current.id, unaccessible_user_or_agent_group_ids])
        end
      end
      temp_scope
    end

    def apply_secret_groups_index_optimization(temp_scope)
      # Check Redis flag for secret groups index optimization AND order by is created_at
      return temp_scope unless Account.current.mee_secret_groups_index_optimization?
      temp_scope.use_index(Account.current.secret_groups_index_name)
    end

    # check to list all department tickets
    def all_dept_tickets?
      @dept_id == ::Ticket::TicketsFilter::REQUESTED_BY_ALL and @department_map.present?
    end

    def all_workspace_tickets?
      @workspace_map.present?
    end

    # check to list specific department tickets
    def dept_tickets?
      @dept_id != ::Ticket::TicketsFilter::REQUESTED_BY_ME and
      @dept_id != ::Ticket::TicketsFilter::REQUESTED_BY_ALL and
      @department_map.present? and
      @department_map.include?(@dept_id)
    end

    def workspace_tickets(ids)
      Account.current.tickets.where(workspace_id: ids)
    end

    # fetchcing tickets by department
    def department_tickets(department_ids)
      Account.current
             .tickets
             .where("#{TicketConstants::DEPARTMENT_ID_COLUMN} in (?)", department_ids)
    end

    def association
      [:ticket_status, :responder, :requester]
    end

    def order_by_clause
      { valid_order_by => valid_order_type }
    end

    def valid_order_by
      return @args[:order_by] if @args[:sort_list].include?(@args[:order_by].to_sym)
      ::Ticket::TicketsFilter::DEFAULT_PORTAL_SORT
    end

    def valid_order_type
      ::Ticket::TicketsFilter::SORT_ORDER_FIELDS_BY_KEY.fetch(@args[:order_type].to_sym, ::Ticket::TicketsFilter::DEFAULT_PORTAL_SORT_ORDER )
    end

    def page_params
      { page: @args[:page], per_page: per_page }
    end

    def per_page
      @args[:per_page].to_i.between?(1, 30) ? @args[:per_page].to_i : 30
    end

    def ticket_list
      @_ticket_list ||= ::Ticket::TicketsFilter.filter_records(@args[:filter].to_sym, User.current, ticket_scope)
        .from_non_archived_workspaces
        .from_portal_workspaces
        .includes(association)
        .order(order_by_clause)
    end
  end
end
