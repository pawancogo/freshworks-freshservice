# frozen_string_literal: true

module Ticket::Channel
  module Phone
    class RecentTicketsController < ::Ticket::TicketsController
      include ::Phone::AuthConcern

    end
  end
end
