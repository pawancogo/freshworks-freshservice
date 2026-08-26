# frozen_string_literal: true
class Ticket::TicketSubscriptionBlueprint < ApplicationBlueprint
  view :api_show do
    fields :id, :user_id
  end

  # with root as subscriptions
  # view :public_api_index do
  #   include_view :api_show
  # end
end
