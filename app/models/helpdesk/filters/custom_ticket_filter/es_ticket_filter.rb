class Helpdesk::Filters::CustomTicketFilter
  module EsTicketFilter
    extend ActiveSupport::Concern

    included do
      include ::Dashboard::Search::FqlHelper
    end

    DEFAULT_FILTERS_FOR_SEARCH = { 
                      spam: "spam:true AND deleted:false",
                      deleted: "deleted:true",
                      spam_deleted: "spam:false AND deleted:false",
                      pending: "status:#{::Ticket::TicketField::TicketStatus::PENDING} AND spam:false AND deleted:false",
                      open: "status:#{::Ticket::TicketField::TicketStatus::OPEN} AND spam:false AND deleted:false",
                      new: "spam:false AND deleted:false AND responder_id:0 AND status:#{::Ticket::TicketField::TicketStatus::OPEN}",
                      incidents: "spam:false AND deleted:false AND ticket_type_id:#{TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::INCIDENT]}",
                      service_requests: "spam:false AND deleted:false AND ticket_type_id:#{TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::SERVICE_REQUEST]}",
                      major_incidents: "spam:false AND deleted:false AND ticket_type_id:#{TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::MAJOR_INCIDENT]}",
                      alerts: "spam:false AND deleted:false AND ticket_type_id:#{TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::ALERT]}"
                      }.deep_freeze

    DEFAULT_FILTER_NAMES = [:unresolved, :new_and_my_open, :monitored_by, :requested_by_me, :overdue, :due_today, :fr_overdue, :ticket_shared_with_me].deep_freeze

    RESOLVED_CLOSED_STATUS = [::Ticket::TicketField::TicketStatus::RESOLVED, ::Ticket::TicketField::TicketStatus::CLOSED].freeze

    def default_filter_for_es_search(filter_name)
      filter_name = filter_name.to_sym
      Time.use_zone(User.current.time_zone) do
        if DEFAULT_FILTER_NAMES.include?(filter_name)
          query = "#{DEFAULT_FILTERS_FOR_SEARCH[:spam_deleted]} AND #{safe_send("#{filter_name}_filter")}"
          filter_name.eql?(:ticket_shared_with_me) ? query : (query + " AND #{created_months_ago(6)}")
        elsif filter_name == :on_hold
          "#{DEFAULT_FILTERS_FOR_SEARCH[:spam_deleted]} AND #{hold_filter}"
        elsif filter_name == :archived_tickets
          eval("#{filter_name}_filter")
        else
          filter = DEFAULT_FILTERS_FOR_SEARCH[filter_name]
          filter ? "#{filter} AND #{created_months_ago(6)}" : all_tickets_filter
        end
      end
    end

    def created_months_ago(months=1)
      "created_at:>'#{Time.zone.now.ago(months.month).beginning_of_day.utc.iso8601}' AND created_at:<'#{Time.zone.now.utc.iso8601}'"
    end

    def monitored_by_filter
      "watcher_ids:#{User.current.id}"
    end

    def ticket_shared_with_me_filter
      "sharer_ids:#{User.current.id}"
    end

    def all_tickets_filter
      created_months_ago(6).concat(" AND #{DEFAULT_FILTERS_FOR_SEARCH[:spam_deleted]}")
    end

    def unresolved_filter
      @statuses ||= to_fql_csv_notation(key: 'status', values: Helpdesk::TicketStatus.unresolved_statuses(Account.current))
      "(#{@statuses})"
    end

    def new_and_my_open_filter
      "(#{to_fql_csv_notation(key: 'responder_id', values: [0, User.current.id])}) AND status: #{::Ticket::TicketField::TicketStatus::OPEN}"
    end

    def requested_by_me_filter
      "requester_id:#{User.current.id}"
    end

    def overdue_filter
      "due_by:<'#{Time.zone.now.utc.iso8601}' AND (#{to_fql_csv_notation(key: 'status', values: Account.current.donot_stop_sla_statuses_from_cache)})"
    end

    def due_today_filter
      "due_by:>'#{Time.zone.now.beginning_of_day.utc.iso8601}' AND due_by:<'#{Time.zone.now.end_of_day.utc.iso8601}' AND (#{to_fql_csv_notation(key: 'status', values: Account.current.donot_stop_sla_statuses_from_cache)})"
    end

    def hold_filter
      @on_hold_statuses ||= to_fql_csv_notation(key: 'status', values: (Account.current.onhold_and_closed_statuses_from_cache - RESOLVED_CLOSED_STATUS))
      "(#{@on_hold_statuses.presence || 'status:null'})"
    end

    def fr_overdue_filter
      "frDueBy:<'#{Time.zone.now.utc.iso8601}'  AND (#{to_fql_csv_notation(key: 'status', values: Account.current.donot_stop_sla_statuses_from_cache)}) AND ticket_states_agent_responded_at:null"
    end

    def archived_tickets_filter
      "#{created_months_ago(12)}"
    end
  end
end
