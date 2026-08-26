# frozen_string_literal: true

module SkillCore
  module Skillsets
    class PublishDelegator < ::BaseDelegator
      attr_reader :workspace

      validate :validate_publish_migration_not_in_progress
      validate :validate_discard_not_in_progress, if: -> { errors.empty? }
      validate :validate_skillset_training_completed, if: -> { errors.empty? }
      validate :validate_atleast_one_active_skillset_exists, if: -> { errors.empty? }

      def initialize(workspace:)
        @workspace = workspace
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

      def validate_skillset_training_completed
        return if ::FreddyConfigs.skillset_training_completed?

        errors.add(:base, I18n.t('activerecord.errors.models.skillset.publish_requires_training'), code: :publish_requires_training)
      end

      def validate_atleast_one_active_skillset_exists
        return if active_non_default_skillsets.exists?

        errors.add(:base, I18n.t('activerecord.errors.models.skillset.publish_requires_active_skillset'), code: :publish_requires_active_skillset)
      end

      def active_non_default_skillsets
        workspace.skillsets.latest.non_default.active
      end
    end
  end
end
