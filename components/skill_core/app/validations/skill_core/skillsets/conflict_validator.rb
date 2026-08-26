# frozen_string_literal: true

module SkillCore
  module Skillsets
    class ConflictValidator
      CONFLICT_KEYS = %i[keywords sample_ticket_ids].freeze

      CONFLICT_OUTPUT_MAP = {
        keywords: :keywords,
        sample_ticket_ids: :tickets
      }.freeze

      attr_reader :skillset, :workspace, :conflicts, :entity_conflicts_validator

      def initialize(context:, entity_conflict_validator_cls: SkillCore::Skillsets::EntityConflictValidator)
        @skillset  = context[:skillset]
        @workspace = context[:workspace] || ::Workspace.current
        @entity_conflicts_validator = entity_conflict_validator_cls.new(skillset)
      end

      def valid?
        return true unless conflicting_meta_keys.any?

        @conflicts = build_conflicts
        conflicts.values.all?(&:empty?)
      end

      private

      def build_conflicts
        peer_skillsets.each_with_object(empty_conflicts) do |peer, result|
          conflicting_meta_keys.each do |meta_key|
            next if peer.meta[meta_key].blank?

            conflicts = send("#{meta_key}_conflicts", peer)
            result[CONFLICT_OUTPUT_MAP[meta_key]].concat(conflicts)
          end
        end
      end

      def peer_skillsets
        scope = workspace.skillsets.latest.conflicting_meta(
          keywords: skillset.meta[:keywords],
          sample_ticket_ids: skillset.meta[:sample_ticket_ids]
        )
        skillset.id.nil? ? scope : scope.where.not(id: skillset.id)
      end

      def keywords_conflicts(peer_skillset)
        peer_keywords = peer_skillset.meta[:keywords]
        overlaps = keywords & peer_keywords
        overlaps.map do |keyword|
          { keyword: keyword, skillset_name: peer_skillset.display_name }
        end
      end

      def sample_ticket_ids_conflicts(peer_skillset)
        entity_conflicts_validator.conflicts_for(target_skillset: peer_skillset, meta_key: :sample_ticket_ids)
      end

      def keywords
        @_keywords ||= skillset.meta[:keywords]
      end

      def conflicting_meta_keys
        @_conflicting_meta_keys ||= CONFLICT_KEYS.select do |key|
          skillset.meta[key]&.any?
        end
      end

      def empty_conflicts
        CONFLICT_OUTPUT_MAP.values.index_with { |_sym| [] }
      end
    end
  end
end
