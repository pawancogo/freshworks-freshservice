# frozen_string_literal: true

module Freddy
  module GenerativeAi
    class ResolvedSimilarTicketsSummaryHandler < BaseHandler
      def initialize(params:)
        super(params: params)
        @ticket_id = @context[:ticket_id]
        @generated_summary = params[:generated_summary][:resolved_similar_tickets].with_indifferent_access
        @resolved_ticket_ids = @context[:resolved_ticket_ids]
      end

      def post_process
        return if @generated_summary.values.all?(&:blank?) || errors.present?
        cache_summary(generated_summary_response)
      end

      private

      def cache_summary(generated_summary_response)
        BaseRedis.add_to_hash(resolved_similar_tickets_summary_key, cache_locale_key, generated_summary_response.to_json)
        BaseRedis.set_expiry(resolved_similar_tickets_summary_key, Ticket::FreddyTicketConstants::RESOLVED_SIMILAR_TICKETS_SUMMARY_EXPIRY)
      end

      def resolved_similar_tickets_summary_key
        Ticket::FreddyTicketConstants::REDIS_KEYS[:resolved_similar_tickets_summary] %
          { account_id: Account.current.id,
            ticket_display_id: @ticket_id,
            user_id: rts_user_id,
            resolved_ids_hash: generate_resolved_ids_hash }
      end

      def cache_locale_key
        Ticket::FreddyTicketConstants.target_language(I18n.locale.to_s)
      end

      def generate_resolved_ids_hash
        Digest::MD5.hexdigest(@resolved_ticket_ids.sort.join('_'))
      end

      def rts_req_body
        {
          generated_text: generated_summary_response,
          prompt_io_trace_id: prompt_io_trace_id,
          errors: errors
        }
      end

      def generated_summary_response
        {
          root_causes: transform_root_causes,
          next_steps: transform_next_steps
        }
      end

      def transform_root_causes
        return [] if @generated_summary.dig(:leading_root_causes).blank?
        @generated_summary[:leading_root_causes].map do |root_cause|
          next if root_cause.blank?
          {
            root_cause: root_cause['root_cause'],
            suggested_tickets: suggested_tickets_hash(root_cause['citations'])
          }
        end
      end

      def transform_next_steps
        return [] if @generated_summary.dig(:next_steps).blank?
        @generated_summary[:next_steps].map do |next_step|
          next if next_step.blank?
          {
            next_step: next_step['next_step'],
            suggested_tickets: suggested_tickets_hash(next_step['citations'])
          }
        end
      end

      def suggested_tickets_hash(suggested_tickets)
        return [] if suggested_tickets.blank?
        tickets = Account.current.tickets.where(id: suggested_tickets)
        Ticket::TicketBlueprint.render_as_hash(tickets, { view: :suggested_similar_ticket_details })
      end
    end
  end
end
