# frozen_string_literal: true

module SkillCore
  module Skillsets
    class SkillsetDelegator < ::BaseDelegator
      attr_reader :workspace, :action, :skillset

      # common validations
      validate :validate_publish_migration_not_in_progress
      validate :validate_discard_not_in_progress, if: -> { errors.empty? }
      validate :validate_latest_version, if: -> { errors.empty? && action != :create }
      validate :validate_active?, if: -> { errors.empty? && [:update, :archive].include?(action) }

      # create validations
      validate :validate_skillsets_limit, if: -> { errors.empty? && action == :create }

      # create and udpate validations
      validate :validate_default_skillset_name_on_day0, if: -> { errors.empty? && [:create, :update].include?(action) }
      validate :validate_name_uniqueness, if: -> { errors.empty? && [:create, :update].include?(action) }
      validate :validate_sample_tickets_exist, :validate_accessible_tickets?, if: -> { errors.empty? && [:create, :update].include?(action) }
      validate :validate_conflicts, if: -> { errors.empty? && [:create, :update].include?(action) }

      # restore validations
      validate :validate_archived?, if: -> { errors.empty? && action == :restore }

      # delete validations
      validate :validate_published_archived?, if: -> { errors.empty? && action == :destroy }

      def initialize(record, options = {})
        super(record)

        @skillset  = record
        @workspace = options[:workspace]
        @action    = options[:action].to_sym
        @override  = options[:override]
      end

      private

      def validate_publish_migration_not_in_progress
        return unless SkillCore::Skillsets::OperationTracker.publish_in_progress?(workspace)

        errors.add(:base, I18n.t('activerecord.errors.models.skillset.publish_migration_in_progress'), code: :publish_migration_in_progress)
      end

      def validate_discard_not_in_progress
        return unless SkillCore::Skillsets::OperationTracker.discard_in_progress?(workspace)

        errors.add(:base, I18n.t('activerecord.errors.models.skillset.discard_in_progress'), code: :discard_in_progress)
      end

      def validate_sample_tickets_exist
        return if sample_ticket_ids.blank?

        invalid_ids = sample_ticket_ids - valid_ticket_ids
        return if invalid_ids.empty?

        errors.add(:base, I18n.t('activerecord.errors.models.skillset.sample_tickets_not_exist', list: invalid_ids.join(', ')))
      end

      def validate_accessible_tickets?
        return if sample_ticket_ids.blank? || sample_ticket_ids_newly_added.blank?

        invalid_ids = sample_ticket_ids_newly_added - accessible_ticket_ids
        return if invalid_ids.empty?

        errors.add(:base, I18n.t('activerecord.errors.models.skillset.sample_tickets_not_accessible', list: invalid_ids.join(', ')))
      end

      # Allowed cases:
      #   - Updating the same record without changing the name.
      #   - A draft can have the same name as its parent (published skillset).
      #
      # Not allowed:
      #   - Any other skillset (published or draft) already has that name.
      #   - A draft tries to use a name from an unrelated skillset.
      #   - Renaming a draft to another skillset’s name (no cross-skillset swaps).
      #   - Deleted skillsets also block reuse (if present in scope).
      #   - Using the reserved default skillset name ("Others") for a non-default skillset.
      def validate_name_uniqueness
        return unless name_taken_by_other_skillset? || used_default_skillset_name?
        errors.add(:name, I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: name.strip), code: :duplicate_name)
      end

      def validate_default_skillset_name_on_day0
        return if ::Config.ws_skillset_config(workspace.display_id).dig(:published_exists)

        errors.add(:name, I18n.t('activerecord.errors.models.skillset.default_name_reserved'), code: :default_name_reserved) if used_default_skillset_name?
      end

      def validate_skillsets_limit
        errors.add(:skillset_limit, I18n.t('activerecord.errors.models.skillset.max_limit_exceeded'), code: :max_skillset_limit_exceed) if workspace_latest_skillsets.count >= SkillCore::Skillsets::Constants::MAX_SKILL_SETS_PER_WORKSPACE
      end

      def validate_active?
        return if skillset.active?

        errors.add(:base, I18n.t('activerecord.errors.models.skillset.cannot_edit_inactive'), code: 'item_not_in_sync')
      end

      def validate_archived?
        return if skillset.archived?

        errors.add(:base, I18n.t('activerecord.errors.models.skillset.cannot_restore_unless_archived'), code: 'item_not_in_sync')
      end

      def validate_published_archived?
        return unless skillset.published?
        return if skillset.archived?

        errors.add(:base, I18n.t('activerecord.errors.models.skillset.cannot_delete_published_unless_archived'), code: 'item_not_in_sync')
      end

      def validate_conflicts
        return if ignore_conflicts?

        validator = conflict_validator
        return if validator.valid?

        errors.add(:base, 'Keywords and sample data below are already mapped',
          code: :conflicting_keywords_and_sample_data, details: { conflicts: validator.conflicts || {} })
      end

      def conflict_validator
        SkillCore::Skillsets::ConflictValidator.new(context: { workspace: workspace, skillset: skillset })
      end

      def validate_latest_version
        return if skillset.is_latest_version?

        errors.add(:base, I18n.t('activerecord.errors.models.skillset.item_not_in_sync'), code: 'item_not_in_sync')
      end

      def valid_ticket_ids
        SkillCore::EntityFetchService.fetch_tickets(display_ids: sample_ticket_ids).pluck(:display_id)
      end

      def accessible_ticket_ids
        SkillCore::EntityFetchService.fetch_permissible_tickets(display_ids: sample_ticket_ids).pluck(:display_id)
      end

      def sample_ticket_ids
        @_sample_ticket_ids ||= skillset.meta[:sample_ticket_ids]
      end

      def sample_ticket_ids_newly_added
        @_sample_ticket_ids_newly_added ||= (skillset.meta_was && skillset.meta_was[:sample_ticket_ids]) ? (sample_ticket_ids - skillset.meta_was[:sample_ticket_ids]) : sample_ticket_ids
      end

      def workspace_latest_skillsets
        workspace.skillsets.latest.non_deleted.non_default
      end

      def name_taken_by_other_skillset?
        # will be ignoring self and parent skillsets for name comparison
        excluded_ids = [skillset.id, skillset.parent_id].compact
        ::Account.current.skillsets.where(name: name.strip).where.not(id: excluded_ids).exists?
      end

      def used_default_skillset_name?
        name.to_s.strip.casecmp?(SkillCore::Skillsets::Constants::DEFAULT_SKILLSET_NAME)
      end

      def ignore_conflicts?
        @override
      end
    end
  end
end
