# frozen_string_literal: true
module TicketSubscriptionsTestHelper
  def create_new_ticket
    ticket = @account.tickets.build({ requester_id: @agent.id, responder_id: @agent.id, source: 1, subject: 'test' })
    ticket.save!
    ticket
  end

  def create_ticket_subscription(user_id, ticket)
    subscription = ticket.subscriptions.find_by(user_id: user_id)
    return subscription if subscription.present?
    subscription = ticket.subscriptions.build(user_id: user_id)
    subscription.save
    subscription
  end

  def subscription_private_show_pattern(subscription)
    {
      subscription: subscription_pattern(subscription)
    }
  end

  def subscription_private_index_pattern(subscription)
    {
      subscriptions: [
        subscription_pattern(subscription)
      ]
    }
  end

  def subscription_pattern(subscription)
    {
      id: subscription.id,
      user_id: subscription.user_id
    }
  end

  def invalid_ticket_id_response(field, message = 'It should be of type Positive Integer', code = 'invalid_value')
    {
      "description":"Validation failed",
      "errors":[
        {
          "field": field,
          "message": message,
          "code": code
        }
      ]
    }
  end

  def multi_error(ticket_error, user_error)
    {
      "description":"Validation failed",
      "errors":[
        {
          "field": ticket_error.first,
          "message": ticket_error.second,
          "code": ticket_error.third
        },
        {
          "field": user_error.first,
          "message": user_error.second,
          "code": user_error.third
        }
      ]
    }
  end
end
