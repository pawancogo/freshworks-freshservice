# frozen_string_literal: true
class Asset::RelationshipWorker < AsyncApiJobs::Worker
  sidekiq_options queue: :async_api_public, retry: 0

  private

  def process_create_relationships(request)
    @response_hash_key_name = :relationships
    success_count = 0
    aggregated_response = {relationships: []}
    request['current_user_id'] = nil if request['channel']
    path = request['channel'] ? '/api/channel/device42/relationships' : '/api/_/relationships'
    request['relationships'].each do |relationship|
      response_code, response = make_internal_api(path, relationship, request['current_user_id'])
      current_response = {}
      if response_code == 201
        current_response['success'] = true
        current_response['relationship'] = response['relationship']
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
