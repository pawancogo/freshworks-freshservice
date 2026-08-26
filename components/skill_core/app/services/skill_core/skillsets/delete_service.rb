# frozen_string_literal: true

module SkillCore
  module Skillsets
    class DeleteService < BaseService
      attr_reader :draft_creator_cls

      def initialize(params: {}, skillset: nil, options: {},
                     draft_creator_cls: ::SkillCore::Skillsets::CreateDraftFromPublished)
        @draft_creator_cls = draft_creator_cls
        super(params: params, skillset: skillset, options: options)
      end

      def call
        return false if invalid_db_data?

        with_optimistic_retry do |retrying|
          skillset.reload if retrying

          ActiveRecord::Base.transaction do
            perform_delete
          end
        end
        return false if failure?

        update_last_modified_at_in_config
        success(skillset)
      end

      private

      def action
        :destroy
      end

      def perform_delete
        if new_draft?
          hard_delete_draft
        elsif existing_draft?
          soft_delete_draft
        else
          create_draft_with_deleted_state
        end
      end

      def new_draft?
        skillset.draft? && skillset.parent_id.nil?
      end

      def existing_draft?
        skillset.draft? && skillset.parent_id.present?
      end

      def hard_delete_draft
        skillset.destroy!
      end

      def soft_delete_draft
        skillset.update!(state: ::SkillCore::Skillsets::Constants::STATE[:deleted])
      end

      def create_draft_with_deleted_state
        draft_creator_cls.new(
          published_skillset: skillset,
          params: { state: ::SkillCore::Skillsets::Constants::STATE[:deleted] }
        ).call
      end
    end
  end
end
