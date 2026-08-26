# frozen_string_literal: true

require 'set'

module Freddy
  module Acl
    class Ticket
      MAX_TICKETS = 30

      SIMILAR_INCIDENT_SUGGESTER = 'similar_incident_suggester'
      ALLOWED_CONTEXT_TYPES = [SIMILAR_INCIDENT_SUGGESTER].freeze

      class << self
        def parent_ticket_from_context(context_id)
          visible_ticket_by_display_id(context_id)
        end

        def accessible_parent_ticket(display_id, user, visible_ticket: nil)
          ticket = visible_ticket || visible_ticket_by_display_id(display_id)
          return nil if ticket.blank? || user.blank?

          (ticket.requester_id == user.id || ticket.accessible_in_helpdesk?(user)) ? ticket : nil
        end

        private

        def visible_ticket_by_display_id(display_id)
          Account.current.tickets.visible.find_by(display_id: display_id)
        end
      end

      def initialize(params:)
        @params = (params.respond_to?(:to_unsafe_h) ? params.to_unsafe_h : params.to_h).with_indifferent_access
        @account = Account.current
      end

      def call
        user
        return { ticket_ids: [] } if ticket_display_ids.empty?

        { ticket_ids: filter_and_map_results(fetch_permissible_tickets) }
      end

      private

      def fetch_permissible_tickets
        tickets = ordered_permissible_tickets_for_display_ids
        return [] if tickets.empty?

        if parent_ticket
          Freddy::SimilarTickets.get_permissible_tickets(tickets.map(&:id), :id, parent_ticket, [], []).take(MAX_TICKETS)
        else
          tickets.take(MAX_TICKETS)
        end
      end

      def ordered_permissible_tickets_for_display_ids
        return [] if ticket_display_ids.empty?
        return [] unless user.agent?

        indexed = @account.tickets.permissible(user).visible.where(display_id: ticket_display_ids).index_by(&:display_id)

        ticket_display_ids.filter_map { |id| indexed[id] }
      end

      def filter_and_map_results(tickets)
        tickets.reject! { |t| downvoted_display_ids.include?(t.display_id) } if filter_downvoted_similar_incidents?
        tickets.map(&:display_id)
      end

      def filter_downvoted_similar_incidents?
        parent_ticket.present? && context_type.to_s == SIMILAR_INCIDENT_SUGGESTER
      end

      def downvoted_display_ids
        @_downvoted_display_ids ||= ::UserFeedback::Feedback.where(sentiment: 'negative', parent_context_id: parent_ticket.display_id, account_id: @account.id).pluck(:context_id).to_set
      end

      def parent_ticket
        @parent_ticket ||= self.class.accessible_parent_ticket(context_id, user)
      end

      def context_id
        return nil unless ParamsHelper.hash_like?(@params[:meta])

        ticket_meta[:context_id]
      end

      def context_type
        return nil unless ParamsHelper.hash_like?(@params[:meta])

        ticket_meta[:context_type]
      end

      def ticket_meta
        @ticket_meta ||= begin
          raw = @params[:meta].respond_to?(:to_unsafe_h) ? @params[:meta].to_unsafe_h : @params[:meta].to_h
          raw.symbolize_keys
        end
      end

      def ticket_display_ids
        @ticket_display_ids ||= Array(@params[:ids]).map(&:to_i).uniq
      end

      def user
        @user ||= @account.users.find(@params[:user_id]).make_current
      end
    end
  end
end
