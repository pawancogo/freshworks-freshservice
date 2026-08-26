# frozen_string_literal: true
class RefreshKnowledgeCues < BaseWorker
  sidekiq_options queue: :scripts

  def perform(args)
    args[:cue_refresh_time] ||= Time.now.iso8601 # this will be removed, param will be sent from freddy
    action_epoch_time = Time.now.utc
    actor = Enrichment::Actor.new()
    options = {
        central_properties: {
          notify_cues: true,
          notify_knowlede_cue_users: notify_agents_on_cue_refresh,
          cues_refreshed_at: args[:cue_refresh_time]
        },
        accept: true,
        payload_type: 'knowledge_cue_refresh',
        event_uuid: UUIDTools::UUID.timestamp_create.hexdigest,
        event_timestamp: action_epoch_time.iso8601(3),
        action_epoch: action_epoch_time.to_f,
        actor_payload: { id: actor.id, name: actor.name, type: actor.type },
        event_info: { ip_address: nil, message_uuid: nil },
        view: :v2
      }
    payload = CentralBlueprint.render_as_hash({}, options)
    payload[:skip_payload_building] = true
    FreshpipeServices::PushToCentral.new(:central_v2).perform(payload)
  end

  private

  def notify_agents_on_cue_refresh
    Account.current.agents_from_cache.each_with_object([]) { |agent, arr| arr << agent.user_id if agent.user.privilege?(:view_manage_knowledge_cues) }
  end
end
