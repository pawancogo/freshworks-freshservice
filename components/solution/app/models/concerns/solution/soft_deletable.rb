# frozen_string_literal: true

module Solution
  module SoftDeletable
    extend ActiveSupport::Concern

    BATCH_SIZE = 500

    included do
      # Default scope to exclude soft-deleted records
      default_scope { where(deleted: false) }

      # Scope to get only deleted records (for trash view)
      scope :only_deleted, -> { unscope(where: :deleted).where(deleted: true) }

      # Scope to get all records including deleted
      scope :with_deleted, -> { unscope(where: :deleted) }

      # Check if soft delete feature is enabled
      def soft_delete_enabled?
        Account.current&.er_solution_soft_delete?
      end

    end

    # Batch updates deleted attribute to reduce DB impact. Use in cascade_soft_delete / cascade_restore.
    # @param relation [ActiveRecord::Relation]
    # @param deleted_value [Boolean]
    # @param metadata [Hash, nil] Optional columns to update in the same batch (e.g. modified_by:, modified_at:).
    #   Use for Article to set deleted_by metadata without triggering save! callbacks (avoids per-record push_to_central).
    def self.update_deleted_in_batches(relation, deleted_value, metadata: nil)
      relation.in_batches(of: BATCH_SIZE) do |batch|
        updates = { deleted: deleted_value }
        updates.merge!(metadata) if metadata.present?
        batch.update_all(updates)
      end
    end

    # Soft delete the record
    def soft_delete!(deleted_by_user = nil)
      raise StandardError, 'Cannot soft delete: record is already in deleted state' if deleted?

      ActiveRecord::Base.transaction do
        mark_as_deleted(deleted_by_user)
        cascade_soft_delete(deleted_by_user) if respond_to?(:cascade_soft_delete, true)
        # Use validate: false to bypass validations (e.g., approval_requested check)
        save!(validate: false)
        true
      end

      true
    end

    # Restore a soft-deleted record
    # @param cascade [Boolean] Whether to cascade restore to children (default: true)
    def restore!(cascade: true)
      raise StandardError, 'Cannot restore: record is not in deleted state' unless deleted?
      raise StandardError, 'Soft delete feature is not enabled' unless soft_delete_enabled?

      ActiveRecord::Base.transaction do
        mark_as_restored
        cascade_restore if cascade && respond_to?(:cascade_restore, true)
        # Use validate: false to bypass validations (e.g., approval_requested check)
        save!(validate: false)
        true
      end

      true
    end

    # Permanently delete the record (only if already soft-deleted)
    def permanent_delete!
      raise ActiveRecord::RecordNotFound, 'Item must be in deleted state to permanently delete' unless deleted?

      ActiveRecord::Base.transaction do
        # Cascade permanent delete to children first
        cascade_permanent_delete if respond_to?(:cascade_permanent_delete, true)

        # Destroy the already-loaded instance (default_scope doesn't affect instance methods)
        # Use destroy! so failures raise and cause the transaction to rollback, ensuring all-or-nothing behavior.
        destroy!
      end
    end

    # Instance method to fetch soft-deleted record for Central Service payload building
    # This is called by FreshpipeServices::PushToCentral#build_payload when the record is not found via default scope
    def fetch_deleted_object(options)
      self.class.with_deleted.find_by(id: options[:central_properties][:id], account_id: options[:account_id] || account_id)
    end

    private

    # Enqueues Solution::SoftDeletable::UpdateAllBatchPerform with all ids. That worker runs preconditions
    # (account context, expected_state_check) then batches ids and delegates to UpdateAllBatchPerform.
    # @param options [Hash] optional :scope, :includes, :batch_size, :expected_deleted
    def enqueue_update_all_batch_perform_in_slices(klass_name, ids, exec_method_name, params = nil, **options)
      return if ids.blank?
      base_args = build_update_all_batch_base_args(klass_name, exec_method_name, params, options)
      SidekiqWorker.enqueue(Solution::SoftDeletable::UpdateAllBatchPerform, base_args.merge(ids: ids))
    end

    def build_update_all_batch_base_args(klass_name, exec_method_name, params, options)
      base_args = { klass_name: klass_name, ids: nil, exec_method_name: exec_method_name, account_id: account_id }
      base_args[:params] = params if params.present?
      base_args[:scope] = options[:scope] if options[:scope].present?
      base_args[:includes] = options[:includes] if options[:includes].present?
      base_args[:batch_size] = options[:batch_size] if options[:batch_size].present?
      base_args[:expected_state_check] = { column: 'deleted', value: options[:expected_deleted] } unless options[:expected_deleted].nil?
      base_args
    end

    # Resolves deleted_by to a user id. Supports User, Integer, Hash (from background jobs), and nil.
    # Sidekiq serializes to JSON, so params may be [{"user" => {"id" => 1, ...}}] - extract id from nested hash.
    # When user_or_id is nil, falls back to User.current&.id so soft-deletes without an explicit user record a deleter.
    def resolve_deleted_by_id(user_or_id)
      return User.current&.id if user_or_id.nil?
      return user_or_id if user_or_id.is_a?(Integer)
      return extract_deleted_by_from_hash(user_or_id) if user_or_id.is_a?(Hash)
      user_or_id.respond_to?(:id) ? user_or_id.id : User.current&.id
    end

    def extract_deleted_by_from_hash(hash)
      nested_user = hash['user'] || hash[:user]
      return nested_user['id'] || nested_user[:id] if nested_user.is_a?(Hash)
      return nested_user.id if nested_user.respond_to?(:id)
      hash['id'] || hash[:id]
    end

    def mark_as_deleted(deleted_by_user)
      self.deleted = true
      set_deleted_metadata(deleted_by_user)
    end

    def mark_as_restored
      self.deleted = false
      clear_deleted_metadata
    end

    # Override in individual models if needed
    def set_deleted_metadata(deleted_by_user)
      # Default implementation - override in models
    end

    # Override in individual models if needed
    def clear_deleted_metadata
      # Default implementation - override in models
    end
  end
end
