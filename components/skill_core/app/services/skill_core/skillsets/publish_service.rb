# frozen_string_literal: true

module SkillCore
  module Skillsets
    class PublishService
      attr_reader :workspace, :response, :reorder_cls, :delegator_cls

      def initialize(options: {}, delegator_cls: SkillCore::Skillsets::PublishDelegator,
                     reorder_cls: SkillCore::Skillsets::ReorderService)
        @options = options
        @workspace = options[:workspace] || ::Workspace.current
        @reorder_cls = reorder_cls
        @delegator_cls = delegator_cls
        @response = nil
      end

      def call
        return false unless publish_allowed?

        BaseRedis.with_lock(lock_key, ttl) do
          with_transaction_retry do
            publish_skillsets
            update_workspace_config
          end

          reorder_skillsets
        end

        enqueue_cleanup_worker

        success(true)
      end

      private

      def publish_allowed?
        delegator = delegator_cls.new(workspace: workspace)
        return true if delegator.valid?

        failure(delegator)
        false
      end

      def publish_skillsets
        if initial_publish?
          promote_drafts_to_published
          create_default_skillset
        else
          perform_publish
        end
      end

      def initial_publish?
        !published_exists?
      end

      def published_exists?
        workspace_config&.dig(:published_exists) || false
      end

      def workspace_config
        @workspace_config ||= ::Config.ws_skillset_config(workspace.display_id)
      end

      # Day 0: Initial Publish
      # - Update all draft skillsets to published status
      # - Insert default Skillset (Others)
      # - Update skillset configuration
      def promote_drafts_to_published
        draft_skillsets.each do |skillset|
          skillset.update!(
            status: ::SkillCore::Skillsets::Constants::STATUS[:published],
            is_latest_version: true
          )
        end
      end

      # Day 1+: Regular Publish
      # - Drafts with Parent: Apply draft changes to the parent and mark parent as is_latest_version = true
      # - Orphan drafts: Update directly to published
      # - Delete processed drafts whose parent has been updated
      def perform_publish
        drafts_with_parent.each do |draft|
          apply_draft_to_parent(draft)
        end

        drafts_without_parent.each do |draft|
          publish_standalone_draft(draft)
        end
      end

      def apply_draft_to_parent(draft)
        parent = draft.parent
        parent.update!(
          name: draft.name,
          description: draft.description,
          meta: draft.meta,
          state: draft.state,
          is_latest_version: true
        )

        draft.destroy!
      end

      def publish_standalone_draft(draft)
        draft.update!(status: ::SkillCore::Skillsets::Constants::STATUS[:published])
      end

      def create_default_skillset
        return if workspace.skillsets.default.exists?

        workspace.skillsets.create!(
          name: "#{SkillCore::Skillsets::Constants::DEFAULT_SKILLSET_NAME}__#{workspace.account_id}_#{workspace.display_id}",
          description: SkillCore::Skillsets::Constants::DEFAULT_SKILLSET_DESCRIPTION,
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          default: true,
          meta: { keywords: [], sample_ticket_ids: [] }
        )
      end

      def update_workspace_config
        skillset_config = Config.ws_skillset(workspace).config
        ::Config.ws_skillset = skillset_config.merge!({
                   workspace: workspace,
                   published_exists: true,
                   last_published_at: Time.zone.now.utc.iso8601
                 })
      end

      def draft_skillsets
        @draft_skillsets ||= workspace.skillsets.draft
      end

      def drafts_with_parent
        @drafts_with_parent ||= draft_skillsets.where.not(parent_id: nil).includes(:parent)
      end

      def drafts_without_parent
        @drafts_without_parent ||= draft_skillsets.where(parent_id: nil)
      end

      def lock_key
        SkillCore::Skillsets::OperationTracker.publish_key(workspace)
      end

      def ttl
        SkillCore::Skillsets::Constants::MIGRATION_LOCK_TTL
      end

      def reorder_skillsets
        reorder_cls.new(workspace: workspace).call
      end

      def enqueue_cleanup_worker
        SidekiqWorker.enqueue(::SkillCore::Skillsets::PurgeWorker, { workspace_id: workspace.display_id, skillset_ids: skillset_ids_to_purge })
      end

      def skillset_ids_to_purge
        workspace.skillsets.where(
          status: ::SkillCore::Skillsets::Constants::STATUS[:published],
          state: ::SkillCore::Skillsets::Constants::STATE[:deleted]
        ).ids
      end

      def with_transaction_retry
        attempt = 0
        begin
          attempt += 1
          ActiveRecord::Base.transaction do
            yield
          end
        rescue ActiveRecord::StaleObjectError
          retry if attempt < SkillCore::Skillsets::Constants::MAX_RETRIES
          raise
        end
      end

      def success(response)
        @response = response
        true
      end

      def failure(response)
        @response = response
        false
      end
    end
  end
end
