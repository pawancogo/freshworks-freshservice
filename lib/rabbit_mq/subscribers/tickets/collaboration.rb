# frozen_string_literal: true

module RabbitMq::Subscribers::Tickets::Collaboration
  def mq_collaboration_ticket_properties(action)
    ticket_identifiers #  here adding for safety handling coz the required ticket info will added in ticket reports callback
  end

  def mq_collaboration_subscriber_properties(action)
    {}
  end

  def mq_collaboration_valid(action, model)
    valid_collab_model?(model) and destroy_action?(action)
  end

  private

  def valid_collab_model?(model)
    model == 'ticket'
   end
end
