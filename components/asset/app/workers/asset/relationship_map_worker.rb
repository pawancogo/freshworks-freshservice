# frozen_string_literal: true
class Asset::RelationshipMapWorker < AsyncApiJobs::Worker
  sidekiq_options queue: :async_api_jobs, retry: 0

  private

  def process_create_relationships(request)
    @response_hash_key_name = :relationships
    success_count = 0
    aggregated_response = {relationships: []}
    request['relationships'].each do |relationship|
      relationship['primary_id'] = request['id']
      relationship['primary_type'] = (request['module_name'] == 'applications') ? 'software' : request['module_name'].singularize
      response_code, response = make_internal_api('/api/_/relationship_maps', relationship, request['current_user_id'])
      current_response = {}
      if response_code == 201
        current_response['success'] = true
        current_response['location_url'] = response['location_url']
        success_count += 1
      else
        current_response['success'] = false
        current_response['errors'] = response['errors']
      end
      aggregated_response[:relationships] << current_response
    end
    [aggregated_response, success_count]
  end
end
