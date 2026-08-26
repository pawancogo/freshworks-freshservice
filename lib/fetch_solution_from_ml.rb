# frozen_string_literal: true

class FetchSolutionFromMl
	include Fdadmin::ApiCallConstants
	include Enrichment::Constant
	class << self
	 	
	    def append_solution_articles(ticket)
        query_param = ticket.subject + " " + ticket.description
        response = from_api(:ML, { query: query_param, query_id: ticket.id, size: 3,
             portal_id: ticket.portal.id, account_id: Account.current.id.to_s, product_name: AppConfig[:app_name]})
        return unless response
        response_content = JSON.parse(response).deep_symbolize_keys
        return unless response_content[:result][:show_result]
        response_content[:result][:portal_id] = ticket.portal.id
        consumer = Enrichment::ConsumerFactory.build(:ML)
        post_enricher = consumer.post_enricher
        post_enricher.enrich(response_content, ticket: ticket)
      end

	    def from_api(consumer_type,args)
	    	begin
	    		request_url =  MlServiceConfig[consumer_type][:url]
  				headers = {
  							"Authorization" => MlServiceConfig[consumer_type][:token],
  							"Content-Type" => MlServiceConfig[consumer_type][:content_type]
  							}
  				api_client = ServiceHelpers::ServiceClient.new(headers, args.to_json, :post, request_url, consumer_type)
  				api_client.make_request
        rescue => e
  				NewRelic::Agent.notice_error(e,{Error: "Error Retriving the Data from the Consumer - #{consumer_type}"})
  				return nil
  			end			
	    end
	end
end