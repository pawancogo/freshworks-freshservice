# frozen_string_literal: true

module Support
  module V2
    module PostIncidentReports
      class IndexService < Support::ApplicationService
        def initialize(params:)
          @params = params
        end

        def call
          {
            filter_list: ::Ticket::PostIncidentReportFilter.filter_list,
            sort_list: ::Ticket::PostIncidentReportFilter.sort_list,
            sort_type_list: ::Ticket::PostIncidentReportFilter.sort_type_list,
            post_incident_reports: Ticket::PostIncidentReportBlueprint.render_as_hash(pirs, view: :support_v2_list),
            meta: page_meta(pirs)
          }
        end

        private

        def pirs
          @pirs ||= Support::V2::PostIncidentReportQuery.new(
            params: @params,
            current_user: current_user,
            current_account: current_account
          ).call
        end

        def page_meta(pirs)
          PaginationBlueprint.support(collection: pirs)
        end
      end
    end
  end
end
