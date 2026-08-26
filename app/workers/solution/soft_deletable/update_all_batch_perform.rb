# frozen_string_literal: true

module Solution
  module SoftDeletable
    # Wrapper for soft-delete cascade jobs. Runs preconditions (expected_state_check),
    # batches ids, then delegates to UpdateAllBatchPerform for each slice.
    class UpdateAllBatchPerform < ::UpdateAllBatchPerform
      sidekiq_options queue: :update_all_batch_perform, retry: 3

      def perform(args)
        Current::MigrationQueue.enable_migration_queue!
        Current::SidekiqPayloadToS3.enable_sidekiq_payload_to_s3!
        process_expected_state_check!(args)
        run_in_batches(args)
      end

      private

      def process_expected_state_check!(args)
        expected_state_check = args[:expected_state_check]
        return if expected_state_check.blank?
        return unless valid_expected_state_check?(expected_state_check)
        raise Solution::SoftDeletable::ExpectedStateNotReachedError unless sample_record_in_expected_state?(args, expected_state_check)
      end

      def valid_expected_state_check?(expected_state_check)
        return true if expected_state_check[:column].present? && expected_state_check.key?(:value)
        Rails.logger.info '[Solution::SoftDeletable::UpdateAllBatchPerform] expected_state_check must have both :column and :value keys'
        false
      end

      # Sample-based check: only verifies the first id in args[:ids] to reduce DB load.
      # Used as a heuristic before processing; not a full batch validation.
      def sample_record_in_expected_state?(args, expected_state_check)
        exec_class = Object.const_get(args[:klass_name])
        column = expected_state_check[:column].to_s
        return true unless exec_class.column_names.include?(column)
        return true if Array(args[:ids]).blank?
        acct_id = Account.current&.id
        return false unless acct_id
        actual_value = fetch_actual_value(exec_class, args, acct_id, column)
        expected_state_values_match?(actual_value, expected_state_check[:value])
      end

      def fetch_actual_value(exec_class, args, acct_id, column)
        relation = build_relation(exec_class, args[:scope])
        relation.where(account_id: acct_id, id: Array(args[:ids]).first).pick(column)
      end

      def expected_state_values_match?(actual_value, expected_value)
        return actual_value.nil? if expected_value.nil?
        actual_value == !!expected_value
      end

      def build_relation(exec_class, scope_val)
        return exec_class if scope_val.blank?
        return exec_class unless exec_class.respond_to?(scope_val)
        result = exec_class.public_send(scope_val.to_sym)
        result.is_a?(ActiveRecord::Relation) ? result : exec_class
      end

      def run_in_batches(args)
        batch_size = [(args[:batch_size] || BulkProcessing::Util::DEFAULT_BATCH_SIZE).to_i, BulkProcessing::Util::DEFAULT_BATCH_SIZE].max
        ids = Array(args[:ids])
        ids.each_slice(batch_size) do |id_slice|
          batch_args = forward_args(args).merge(ids: id_slice)
          ::UpdateAllBatchPerform.new.perform(batch_args)
        end
      end

      def forward_args(args)
        args.except(:expected_state_check)
      end
    end
  end
end
