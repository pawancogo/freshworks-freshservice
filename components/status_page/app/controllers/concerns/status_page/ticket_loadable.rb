# frozen_string_literal: true

module StatusPage
  module TicketLoadable
    extend ::ActiveSupport::Concern

    private

    def load_ticket
      @ticket = current_account.tickets.permissible(current_user).find_by(display_id: params[:ticket_id])
      log_and_render_404 unless @ticket
    end

    def change_current_workspace
      @ticket.workspace.make_current
    end
  end
end
