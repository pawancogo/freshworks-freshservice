# frozen_string_literal: true
class ImportLogsHelper
  class << self
    def central_push(message)
      return if (import_id = RequestStore.read(:import_id)).blank?
      payload = CentralBlueprint.render_as_hash({}, get_options(import_id, message))
      payload[:skip_payload_building] = true
      FreshpipeServices::PushToCentral.new(:central_v2).perform(payload)
    end

    def get_options(import_id, msg)
      actor = Enrichment::Actor.new
      {
          payload_type: 'import_log',
          central_properties: {import_id: "#{import_id}", message: msg},
          class_name: 'ImportLog',
          actor_payload: {id: actor.id, name: actor.name, type: actor.type},
          central_operation: 'create',
          action_epoch: Time.now.utc.to_f,
          event_uuid: UUIDTools::UUID.timestamp_create.hexdigest.to_s,
          view: :v2
      }
    end
  end
end
