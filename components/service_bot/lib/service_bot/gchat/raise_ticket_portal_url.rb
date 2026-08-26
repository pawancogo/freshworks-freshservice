# frozen_string_literal: true

module ServiceBot
  module Gchat
    # Builds /support/tickets/new portal URLs for GChat (openLink buttons, not experience action IDs).
    module RaiseTicketPortalUrl
      module_function

      PORTAL_PATH_FRAGMENT = '/support/tickets/new'

      def build(user:, query_text:, trace_id:, conversation_id:, is_helpful: false, workspace_id: nil)
        qt = query_text.to_s[0..500]
        account = Account.current
        params = {
          host: WorkspaceStrategies::Helpers::User.fetch('portal', nil, user).host,
          protocol: 'https',
          query_text: qt,
          trace_id: trace_id,
          conversation_id: conversation_id,
          is_helpful: is_helpful,
          description: qt
        }.compact
        if workspace_id.present? && account.support_v2?
          wid = workspace_id.to_i
          ws = account.workspaces_from_cache_by_display_ids[wid]
          params[:workspace_id] = wid if ws&.active?
        end
        Rails.application.routes.url_helpers.support_tickets_new_url(params)
      end

      def raise_ticket_link?(url)
        url.to_s.include?(PORTAL_PATH_FRAGMENT)
      end
    end
  end
end
