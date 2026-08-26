# frozen_string_literal: true
module ServiceObjects
  module Catalog
    class PushCategoryToIris < ApplicationService
      def initialize(current_category:)
        @current_category = current_category
        @actor = Enrichment::Actor.new
        @category_refresh_time = Time.now.iso8601
        @action_epoch_time = Time.now.utc
      end

      def call
        options = {
          central_properties: {
            notify_category_update: true,
            notify_category_update_users: notify_agents_category_refresh,
            category_updated_at: @category_refresh_time,
            category_name: @current_category.name
          },
          accept: true,
          payload_type: 'catalog_category_move_update',
          event_uuid: UUIDTools::UUID.timestamp_create.hexdigest,
          event_timestamp: @action_epoch_time.iso8601(3),
          action_epoch: @action_epoch_time.to_f,
          actor_payload: {
            id: @actor.id,
            name: @actor.name,
            type: @actor.type
          },
          event_info: { ip_address: nil, message_uuid: nil },
          view: :v2
        }

        payload = CentralBlueprint.render_as_hash({}, options)
        payload[:skip_payload_building] = true
        FreshpipeServices::PushToCentral.new(:central_v2).perform(payload)
        true
      end

      private

      def notify_agents_category_refresh
        if ::User.current.privilege?(:admin_tasks)
          ::Account.current.agents_from_cache.map(&:user_id)
        else
          []
        end
      end
    end
  end
end
