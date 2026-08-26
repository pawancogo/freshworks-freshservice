# frozen_string_literal: true

module Ticket
  class XlaEntityMetricsBuilder
    attr_reader :ticket, :reports_hah

    def initialize(ticket)
      @ticket = ticket
      @reports_hah = ticket.reports_hash || {}
    end

    def call
      {
        resolution_time_bhrs: resolution_time_percentage,
        avg_agent_response_time: avg_agent_response_time,
        fr_due_by: fr_due_by_percentage,
        reopen_count: reopen_count,
        public_reassignment_count: public_reassignment_count,
        resolution_note: resolution_note_status,
        requester_update_frequency: requester_update_frequency,
        requester_response_count: requester_response_count
      }
    end

    def protips_display_overrides
      overrides = {
        reopen_count:               { unit: 'count' },
        public_reassignment_count:  { unit: 'count' },
        requester_update_frequency: { unit: 'count' },
        requester_response_count:   { unit: 'count' },
        resolution_note:            { unit: 'boolean' }
      }
      overrides[:resolution_time_bhrs] = sla_display_override(
        deadline:        ticket.due_by,
        target_seconds:  sla_detail&.resolution_time.to_i,
        elapsed_seconds: resolution_time_bhrs_consumed
      )
      overrides[:fr_due_by] = sla_display_override(
        deadline:        ticket.frDueBy,
        target_seconds:  sla_detail&.response_time.to_i,
        elapsed_seconds: first_response_bhrs_consumed
      )
      overrides.compact
    end

    private

    # --- Percentage-based SLA metrics ---

    def resolution_time_percentage
      target = sla_detail&.resolution_time.to_i
      return nil unless target.positive?

      worked = resolution_time_bhrs_consumed
      return nil if worked.nil?

      (worked.to_f / target) * 100
    end

    def fr_due_by_percentage
      target = sla_detail&.response_time.to_i
      return nil unless target.positive?

      worked = first_response_bhrs_consumed
      return nil if worked.nil?

      (worked.to_f / target) * 100
    end

    # Memoised so the percentage computation and the protips_display_overrides
    # computation don't both pay the BusinessCalendar / business_time_until
    # cost.
    def resolution_time_bhrs_consumed
      return @resolution_time_bhrs_consumed if defined?(@resolution_time_bhrs_consumed)

      ticket_state = ticket.ticket_states
      persisted    = ticket_state&.resolution_time_by_bhrs.to_i

      @resolution_time_bhrs_consumed =
        if ticket_state.nil? || ticket_state.sla_timer_stopped_at.present?
          persisted
        else
          since = ticket_state.resolution_time_updated_at || ticket.created_at
          persisted + business_hours_between(since, Time.zone.now).to_i
        end
    end

    def first_response_bhrs_consumed
      return @first_response_bhrs_consumed if defined?(@first_response_bhrs_consumed)

      actual_first_response = ticket.ticket_states&.first_resp_time_by_bhrs
      @first_response_bhrs_consumed =
        if actual_first_response.present?
          actual_first_response
        else
          until_time = ticket.ticket_states&.sla_timer_stopped_at || Time.zone.now
          business_hours_between(ticket.created_at, until_time)
        end
    end

    def sla_display_override(deadline:, target_seconds:, elapsed_seconds:)
      {
        value:           deadline.utc.iso8601,
        unit:            'seconds',
        elapsed_seconds: elapsed_seconds.to_i,
        threshold_basis: target_seconds
      }
    end

    def business_hours_between(from_time, to_time)
      return nil if from_time.blank? || to_time.blank?

      bhrs = nil
      BusinessCalendar.execute(ticket.group, ticket) do
        bhrs = Time.zone.parse(from_time.to_s)
                         .business_time_until(Time.zone.parse(to_time.to_s), ticket.business_hour)
      end
      bhrs
    end

    def sla_detail
      return @sla_detail if defined?(@sla_detail)

      sla_policy = ticket.sla_policy
      @sla_detail = sla_policy&.sla_details&.find_by(priority: ticket.priority)
    end

    # --- Time-based metrics (in seconds, unit conversion happens in xla computation service) ---

    def avg_agent_response_time
      ticket.avg_agent_response_time_by_bhrs.to_f
    end

    # --- Count-based metrics ---

    def reopen_count
      reports_hah['reopened_count'].to_i
    end

    def public_reassignment_count
      reports_hah['agent_reassigned_count'].to_i
    end

    def requester_update_frequency
      reports_hah['requester_update_count'].to_i
    end

    def requester_response_count
      reports_hah['customer_reply_count'].to_i
    end

    # --- boolean-based metrics ---

    def resolution_note_status
      (ticket.resolution_notes.present? && ticket.resolution_notes.notes_html.present?) ? true : false
    end
  end
end
