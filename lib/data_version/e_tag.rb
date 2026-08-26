# frozen_string_literal: true

module DataVersion
  module ETag
    extend ActiveSupport::Concern

    module ClassMethods
      def render_etag(action_entity_map:)
        raise ArgumentError, 'Invalid action_entity_map' unless action_entity_map.is_a?(Hash) && action_entity_map.present?

        cattr_reader :etag_entity_map
        around_action :respond_with_etag, if: -> do
          can_respond_with_etag? && etag_entity_map.key?(action_name.to_sym)
        end

        class_variable_set(:@@etag_entity_map, action_entity_map.symbolize_keys!)
      end
    end

    private

    def respond_with_etag
      if etag_matched?
        set_etag
        head 304
      else
        yield
        set_etag
      end
    end

    def etag_matched?
      header_version = request.headers['If-None-Match']
      header_version.present? && header_version == entity_etag
    end

    def set_etag
      response.headers['ETag'] = entity_etag
      response.headers['Cache-Control'] = 'private'
    end

    def entity_etag
      @_entity_etag ||= DataVersion::Account.etag_for(account_id: ::Account.current.id, entity: etag_entity_map[action_name.to_sym])
    end

    def can_respond_with_etag?
      !channel_api? && private_api?
    end
  end
end
