# frozen_string_literal: true

module Ticket
  module XlaPolicyConfig
    extend Policy::BasePolicyConfig

    XLA_CONDITION_FIELDS = %w[
      requester_id responder_id group_id department_id
      workspace_id email_config_id
      status priority urgency impact source ticket_type
      category sub_category item_category
      multi_select ticket_additional_data
    ].freeze

    class << self
      def module_type
        :ticket
      end

      def policy_type
        :xla_policy
      end

      def blueprint
        ::Ticket::TicketBlueprint
      end

      def blueprint_view
        :xla_condition_fields
      end

      def entity_metrics_builder
        ::Ticket::XlaEntityMetricsBuilder
      end

      def should_evaluate?(ticket)
        return true if super

        invalid_xla_policy_binding?(ticket)
      end

      def condition_fields_changed?(ticket)
        return true if ticket.flexifield&.changed? ||
                       ticket.catalog_requested_item_added ||
                       ticket.itil_ticket&.approval_status_changed?

        XLA_CONDITION_FIELDS.any? { |field| ticket.safe_send("#{field}_changed?") }
      end

      def custom_fields_hash(ticket)
        ticket.custom_field_via_cache_for_api || {}
      end

      # Compute XLA score in every case EXCEPT:
      #   * no XLA policy is bound (nothing to score against), or
      #   * the ticket was already sitting in a RESOLVED/CLOSED state going
      #     into this transaction (metadata-only edit on a done ticket, or
      #     RESOLVED <-> CLOSED shuffle).
      #
      # `resolved_now?` is true only when the ticket just entered the done
      # band from a non-done state in the current transaction, so the
      # check "active now OR just transitioned" captures every case in
      # which the final score would differ from the persisted one.
      #
      # Works correctly for both call sites:
      #   * save path (after_commit)    -> `resolved_now?` reflects the
      #                                    in-progress transition; we
      #                                    recompute for legitimate
      #                                    state changes including the
      #                                    transition into terminal.
      #   * live path (live score API)  -> `@model_changes` is unset / blank
      #                                    on the ticket, so we skip calling
      #                                    `resolved_now?`; resolved tickets
      #                                    refuse fresh compute and the caller
      #                                    falls back to the persisted snapshot.
      def should_compute_score?(ticket)
        return false if ticket.xla_detail&.xla_policy_id.blank?
        return true unless ticket.send(:is_resolved_or_closed?)

        xla_ticket_resolved_transition_this_save?(ticket)
      end

      private

      # `Helpdesk::Ticket#resolved_now?` reads the ticket's `@model_changes`, which is
      # only populated during persistence. Live/read-only callers must not invoke it when
      # that hash is missing or blank — otherwise `nil.key?` raises inside the model.
      def xla_ticket_resolved_transition_this_save?(ticket)
        model_changes = ticket.instance_variable_get(:@model_changes)
        return false if model_changes.blank?

        ticket.resolved_now?
      end

      def invalid_xla_policy_binding?(ticket)
        return true if ticket.xla_detail&.xla_policy_id.blank?

        policy_details = ticket.cached_xla_policy_details
        policy_details.blank? || !policy_details[:active]
      end
    end
  end
end
