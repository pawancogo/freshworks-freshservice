# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class PostIncidentReportHandler < BaseHandler
      include Redis::OthersRedis

      attr_reader :ticket, :generated_text

      # Based on the response from freddy, PIR's are created or errors are processed through RTS notification
      def initialize(params:)
        super(params: params)
        @ticket = find_ticket
        @generated_text = params[:generated_text].reduce({}, :merge) if params[:generated_text].present?
      end

      def pre_process
        if valid_for_processing?
          transform_generated_text
          save_post_incident_report
          set_retention_period
          send_success_email_to_user
        end
        remove_redis_key
      end

      private

      # If generated_text is not present, then errors are processed through RTS
      def skip_rts?
        !!generated_text
      end

      def find_ticket
        ticket_id = @context[:ticket_id]
        Account.current.tickets.find_by(display_id: ticket_id) if ticket_id.present?
      end

      def valid_for_processing?
        generated_text.present? && ticket.present?
      end

      # Converting all P tags to div tags as frola will apply auto padding for p tags
      def transform_generated_text
        generated_text.transform_values! do |v|
          html_content = MarkdownUtils.markdown_to_html(v)
          Nokogiri::HTML.fragment(html_content).tap do |doc|
            doc.search('p').each { |p| p.name = 'div' }
          end.to_html
        end
      end

      # If we have PIR already present for the ticket, The service will delete the existing one and creates a new one
      def save_post_incident_report
        params = { content_html: construct_content_html, subject: ticket.subject }.tap do |hsh|

            hsh[:post_incident_report_template_id] = @context[:post_incident_report_template_id]
            hsh[:is_related_incident_enabled] = @context[:is_related_incident_enabled]
        end
        @response = ::Ticket::PostIncidentReport::CreateService.call(ticket, params)
      end

      def send_success_email_to_user
        user = Account.current.users.find_by(id: @context[:user_id])
        email_params = build_email_params(user)
        PostIncidentReportNotifier.send_with_sidekiq(:freddy_generated_pir, email_params, ticket)
      end

      def set_retention_period
        @response.item.schedule_delete_job
      end

      def build_email_params(user)
        {
          subject: I18n.t('post_incident_reports.freddy_ai.email_subject', ticket_human_display_id: ticket.human_display_id),
          to: user.email,
          from: ticket.friendly_reply_email,
          content: I18n.t('post_incident_reports.freddy_ai.email_body', **email_body_params(user))
        }
      end

      def email_body_params(user)
        {
          agent_name: user.name,
          ticket_human_display_id: ticket.human_display_id,
          ticket_subject: CGI.escapeHTML(ticket.subject.to_s),
          ticket_display_id: ticket.display_id,
          pir_human_display_id: @response.item.human_display_id,
          full_domain: current_portal&.portal_url || ticket.portal.host,
          helpdesk_name: Account.current.portal_name,
          freddy_pir_retention_period: ::Ticket::PostIncidentReport::Constants::FREDDY_PIR_RETENTION_PERIOD
        }
      end

      def current_portal
        Portal.current&.main_portal ? nil : Portal.current
      end

      def remove_redis_key
        BaseRedis.remove_key(redis_key)
      end

      def redis_key
        Ticket::FreddyTicketConstants::REDIS_KEYS[:post_incident_report] % { account_id: Account.current.id, ticket_display_id: @context[:ticket_id] }
      end

      # Parse the response from the freddy and update the default template
      def construct_content_html
        template = ::Ticket::PostIncidentReport::Constants.default_template
        doc = Nokogiri::HTML::DocumentFragment.parse(template)
        update_document_with_generated_text(doc)
      end

      def update_document_with_generated_text(doc)
        generated_text.each do |key, value|
          div_id = "##{key.tr(' ', '-').downcase}"
          div = doc.at_css(div_id)
          div.inner_html = value if div
        end
        doc.to_html
      end
    end
  end
end
