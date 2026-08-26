# frozen_string_literal: true

module Support
  module V2
    class PostIncidentReportQuery
      def initialize(params:, current_user:, current_account:, page_params: nil)
        @params = params
        @current_user = current_user
        @current_account = current_account
        @page_params = page_params || extract_page_params
      end

      def call
        post_incident_reports
      end

      private

      def post_incident_reports
        @post_incident_reports ||= case filter_param
        when ::Ticket::PostIncidentReportFilter::SHARED_WITH_ME_FILTER
          shared_with_me
        else
          all
        end
      end

      def filter_param
        @filter_param ||= @params[:filter] || default_filter_for_user
      end

      def default_filter_for_user
        @current_user&.helpdesk_agent? ? ::Ticket::PostIncidentReportFilter::ALL_FILTER : ::Ticket::PostIncidentReportFilter::SHARED_WITH_ME_FILTER
      end

      def all
        Support::V2::PostIncidentReports::FilteredPirs.new(
          filter_type: :privileged,
          order_clause: order_clause,
          page_params: @page_params
        ).call
      end

      def shared_with_me
        Support::V2::PostIncidentReports::FilteredPirs.new(
          filter_type: :shared_with_me,
          pir_ids: shared_pir_ids,
          order_clause: order_clause,
          page_params: @page_params
        ).call
      end

      def shared_pir_ids
        @shared_pir_ids ||= Itil::Sharer.by_user(@current_user.id)
                               .where(module_type: ::Ticket::PostIncidentReportFilter::PIR_MODULE_TYPE_ENUM_VALUE)
                               .pluck(:module_id)
                               .map(&:to_i)
      end

      def order_clause
        order_by = @params[:order_by].presence || ::Ticket::PostIncidentReportFilter::DEFAULT_SORT.to_s
        order_type = @params[:order_type]&.downcase&.presence || ::Ticket::PostIncidentReportFilter::DEFAULT_SORT_ORDER.to_s
        "post_incident_reports.#{order_by} #{order_type}"
      end

      def extract_page_params
        {
          page: extract_page,
          per_page: extract_per_page
        }
      end

      def extract_page
        page_value = @params[:page].to_i
        (page_value <= 0 || page_value > Support::V2::Pagination::MAX_PAGE) ? Support::V2::Pagination::DEFAULT_PAGE : page_value
      end

      def extract_per_page
        per_page_value = @params[:per_page].to_i
        per_page_value.between?(1, Support::V2::Pagination::PER_PAGE) ? per_page_value : Support::V2::Pagination::PER_PAGE
      end
    end
  end
end
