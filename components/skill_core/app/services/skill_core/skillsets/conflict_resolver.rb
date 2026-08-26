# frozen_string_literal: true

module SkillCore
  module Skillsets
    class ConflictResolver
      CONFLICT_KEYS = %i[keywords sample_ticket_ids].freeze

      attr_reader :skillset, :workspace, :draft_creator_cls, :logger_cls

      def initialize(skillset:,
                     draft_creator_cls: SkillCore::Skillsets::CreateDraftFromPublished,
                     logger_cls: TaggedLogWriter)
        @skillset = skillset
        @workspace = skillset.workspace
        @draft_creator_cls = draft_creator_cls
        @logger_cls = logger_cls
      end

      def call
        return unless skillset_meta_exists?

        remove_conflicts_from_peer_skillsets
      rescue => err
        log_error(err)
        raise
      end

      private

      def remove_conflicts_from_peer_skillsets
        conflicting_skillsets.each do |conflict_skillset|
          updated_meta = remove_conflicts_from_meta(conflict_skillset.meta)
          update_or_create_draft(conflict_skillset, updated_meta)
        end
      end

      def conflicting_skillsets
        scope = workspace.skillsets.latest.conflicting_meta(
          keywords: skillset.meta[:keywords],
          sample_ticket_ids: skillset.meta[:sample_ticket_ids]
        )
        skillset.id.nil? ? scope : scope.where.not(id: skillset.id)
      end

      def remove_conflicts_from_meta(meta)
        CONFLICT_KEYS.each do |key|
          meta[key] = Array(meta[key]) - Array(skillset.meta[key])
        end
        meta
      end

      def update_or_create_draft(skill_set, meta)
        if skill_set.draft?
          skill_set.update!(meta: meta)
        else
          draft_creator_cls.new(published_skillset: skill_set, params: { meta: meta } ).call
        end
      end

      def skillset_meta_exists?
        CONFLICT_KEYS.any? { |key| skillset.meta[key]&.any? }
      end

      def log_error(err)
        logger_cls.error(
          msg: "Error while resolving skillset conflicts for skillset #{skillset.id} - #{err.message}\n#{err.backtrace.join("\n")}",
          tag: 'SkillsetCallbacks'
        )
      end
    end
  end
end
