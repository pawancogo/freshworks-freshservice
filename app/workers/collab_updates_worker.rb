class CollabUpdatesWorker < BaseWorker

  sidekiq_options queue: :collaboration_publish, retry: 5, dead: true, failures: :exhausted

  def perform(params)
    begin
      params.symbolize_keys!
      return collab_agent_updates(params) if params[:agent_update]     
      exchange = params[:exchange_key]
      key = params[:route_key] || ""
      msg = params[:body]
      if valid_collab_routing_key?(exchange, key)
        $collab_agent_update_queue.send_message(message_body: msg)
      end
    rescue => e
      Rails.logger.error("CollabUpdatesWorker Sidekiq - SQS Connection error : #{e.message} - Account ID : #{Account.current.id}")
    end
  end

  private

  def valid_collab_routing_key?(exchange, key)
    ((exchange == 'account') && key[0] == "1") || exchange == 'user' || exchange == 'ticket'
  end

  def collab_agent_updates(params)
    Ticket::Collaboration.new.update_agent_for_convo(params)
  end
  
end