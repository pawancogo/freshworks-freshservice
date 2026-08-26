# frozen_string_literal: true

module SkillCore
  module Skillsets
    class EntityConflictValidator
      ENTITY_FETCHER = {
        sample_ticket_ids: :fetch_tickets
      }.freeze

      attr_reader :source_skillset, :entity_fetcher_cls

      def initialize(source_skillset, entity_fetcher_cls: SkillCore::EntityFetchService)
        @source_skillset = source_skillset
        @entity_fetcher_cls = entity_fetcher_cls
        @entities_by_key = {}
      end

      def conflicts_for(target_skillset:, meta_key:)
        shared_ids = source_ids(meta_key) & target_ids(target_skillset, meta_key)
        return [] if shared_ids.empty?

        shared_ids.filter_map do |id|
          entity = fetch_entities(meta_key)[id]
          build_conflict(target_skillset, entity) if entity
        end
      end

      private

      def fetch_entities(meta_key)
        @entities_by_key ||= {}

        @entities_by_key[meta_key] ||= begin
          ids = source_ids(meta_key)
          return {} if ids.empty?

          records = entity_fetcher_cls.send(ENTITY_FETCHER[meta_key], display_ids: ids)
          records.index_by(&:display_id)
        end
      end

      def source_ids(meta_key)
        Array(source_skillset.meta[meta_key])
      end

      def target_ids(target_skillset, meta_key)
        Array(target_skillset.meta[meta_key])
      end

      def build_conflict(target_skillset, entity)
        {
          human_display_id: entity.human_display_id,
          display_id: entity.display_id,
          subject: entity.subject,
          skillset_name: target_skillset.display_name
        }
      end
    end
  end
end
