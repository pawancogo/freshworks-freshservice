# frozen_string_literal: true

module SkillCore
  module Skillsets
    class UpdateService < BaseService
      attr_reader :draft_creator_cls, :conflicts_resolver_cls

      def initialize(params: {}, skillset: nil, options: {},
                     draft_creator_cls: ::SkillCore::Skillsets::CreateDraftFromPublished,
                     conflicts_resolver_cls: ::SkillCore::Skillsets::ConflictResolver)
        @draft_creator_cls = draft_creator_cls
        @conflicts_resolver_cls = conflicts_resolver_cls
        super(params: params, skillset: skillset, options: options)
      end

      def call
        return false if invalid_params?

        return false if out_of_sync?

        sanitize_params
        assign_attributes
        return false if invalid_db_data?

        with_optimistic_retry do |retrying|
          if retrying
            skillset.reload
            assign_attributes
          end

          assign_state_attributes

          ActiveRecord::Base.transaction do
            resolve_conflicts_after_update if override?
            update_item
          end
        end
        return false if failure?

        update_last_modified_at_in_config
        success(skillset)
      end

      private

      def action
        options[:action]&.to_sym || :update
      end

      def override?
        options[:override]
      end

      def assign_attributes
        params[:meta] = skillset.meta.merge(params[:meta]) if params.key?(:meta)
        skillset.assign_attributes(params.slice(:name, :description, :meta))
      end

      def assign_state_attributes
        skillset.assign_attributes(params.slice(:state))
      end

      def update_item
        if skillset.draft?
          skillset.save!
        else
          @skillset = create_draft_from_published
        end
      end

      def create_draft_from_published
        draft_creator_cls.new(
          published_skillset: skillset,
          params: params.slice(:name, :description, :meta, :state)
        ).call
      end

      def resolve_conflicts_after_update
        conflicts_resolver_cls.new(skillset: skillset).call
      end

      def out_of_sync?
        version = params.delete(:version)
        return false if version == skillset.lock_version

        skillset.errors.add(:version, I18n.t('activerecord.errors.models.skillset.item_not_in_sync'), code: :item_not_in_sync)
        failure(skillset)
        true
      end
    end
  end
end
