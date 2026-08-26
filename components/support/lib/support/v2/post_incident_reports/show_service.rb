# frozen_string_literal: true

module Support
  module V2
    module PostIncidentReports
      class ShowService < Support::ApplicationService
        def initialize(post_incident_report:)
          @post_incident_report = post_incident_report
        end

        def call
          if should_redirect_to_agent_portal?
            {
              payload: redirect_payload,
              redirect_url: agent_portal_url
            }
          else
            {
              payload: post_incident_report_payload,
              redirect_url: nil
            }
          end
        end

        def should_redirect_to_agent_portal?
          return false unless @post_incident_report&.ticket
          return false unless privileged_scoper_instance.manage_tickets_privilege_in_workspace?(@post_incident_report.workspace_id)

          true
        end

        def redirect_payload
          {
            redirect: true,
            location: agent_portal_url
          }
        end

        def post_incident_report_payload
          {
            redirect: false,
            post_incident_report: Ticket::PostIncidentReportBlueprint.render_as_hash(
              @post_incident_report,
              view: :support_v2_show
            )
          }
        end

        def agent_portal_url
          Ticket::PostIncidentReportFilter.agent_portal_pir_url(
            current_account,
            @post_incident_report.ticket.display_id
          )
        end

        def pir_permission?
          return false unless @post_incident_report

          # Check if PIR is accessible via privileged scoper (manage_tickets)
          return true if pir_accessible_in_privileged_scoper?

          # Check if PIR is accessible via shared scoper (explicitly shared)
          pir_accessible_in_shared_scoper?
        end

        private

        def pir_accessible_in_privileged_scoper?
          return false unless @post_incident_report

          privileged_scoper.where(id: @post_incident_report.id).exists?
        end

        def pir_accessible_in_shared_scoper?
          return false unless @post_incident_report
          return false if shared_pir_ids.empty?

          # For shared PIRs, if the PIR ID is in the shared list, allow access
          # No need to check workspace restrictions for shared PIRs
          shared_pir_ids.include?(@post_incident_report.id)
        end

        def privileged_scoper
          @privileged_scoper ||= privileged_scoper_instance.scoper
        end

        def privileged_scoper_instance
          @privileged_scoper_instance ||= Support::V2::PostIncidentReports::FilteredPirs.new(filter_type: :privileged)
        end

        def shared_scoper
          @shared_scoper ||= Support::V2::PostIncidentReports::FilteredPirs.new(
            filter_type: :shared_with_me,
            pir_ids: shared_pir_ids
          ).scoper
        end

        def shared_pir_ids
          @shared_pir_ids ||= Itil::Sharer.by_user(current_user.id)
                                          .where(module_type: Ticket::PostIncidentReportFilter::PIR_MODULE_TYPE_ENUM_VALUE)
                                          .pluck(:module_id)
                                          .map(&:to_i)
        end
      end
    end
  end
end
