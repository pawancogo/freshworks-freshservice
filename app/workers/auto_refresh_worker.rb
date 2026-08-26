class AutoRefreshWorker < BaseWorker

  	sidekiq_options :queue => :auto_refresh, :retry => 5, :dead => true, :failures => :exhausted

   	def perform(args)
	    args.symbolize_keys!
	    account = Account.current
	    begin
	    	exchange_key = args[:exchange_key]

	    	if agent_collision_routing_key?(exchange_key)
	    		$sqs_agent_collision.send_message(message_body: args[:body])

		    	if autorefresh_routing_key?(exchange_key)
		    		properties = JSON.parse(args[:body]).tap{ |h| h.delete("subscriber_properties") } # remove the unwanted model changes
		    		# ticket_properties = properties["subscriber_properties"]["auto_refresh"].delete("model_changes")  if properties.dig("subscriber_properties", "auto_refresh", "model_changes")
		    		$sqs_autorefresh.send_message(message_body: properties.to_json)
		    	end
	    	end
	    rescue => e
	   		Rails.logger.debug "AutoRefreshWorker Sidekiq - SQS Connection error : #{e.message} ~~ Account id: #{account.id}"
	   		NewRelic::Agent.notice_error(e,{:description => "AutoRefresh Sidekiq Worker - SQS Connection error", :account_id => account.id})
	    end
  	end

  	protected

 	def autorefresh_routing_key?(exchange)
    	exchange.starts_with?("ticket")
 	end

    def agent_collision_routing_key?(exchange)
    	exchange.starts_with?("ticket") || exchange.starts_with?("note")
    end

end