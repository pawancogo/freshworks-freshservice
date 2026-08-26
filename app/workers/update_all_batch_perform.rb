# frozen_string_literal: true

class UpdateAllBatchPerform < BaseWorker

  sidekiq_options queue: :update_all_batch_perform, failures: :exhausted

  WHITELISTED_PRIVATE_METHODS = %w(push_to_central_v2 soft_delete_folder_metadata restore_folder_metadata).freeze

  def perform(args)
    Current::MigrationQueue.enable_migration_queue!
    Current::SidekiqPayloadToS3.enable_sidekiq_payload_to_s3!
    exec_class = Object.const_get(args[:klass_name])
    acct_id = Account.current&.id
    return unless acct_id
    where_cond = { account_id: acct_id, id: args[:ids] }
    scope_val = args[:scope]
    relation = build_relation(exec_class, scope_val)
    relation = relation.includes(args[:includes]) if args[:includes].present?
    exec_method_name = args[:exec_method_name]
    exec_public_method(relation, where_cond, args) && return if exec_method_name.present? && exec_class.public_method_defined?(exec_method_name)
    exec_private_method(relation, where_cond, args) if WHITELISTED_PRIVATE_METHODS.include?(exec_method_name) && exec_class.private_method_defined?(exec_method_name)
  end

  private

  def build_relation(exec_class, scope_val)
    return exec_class if scope_val.blank?
    return exec_class unless exec_class.respond_to?(scope_val)
    result = exec_class.public_send(scope_val.to_sym)
    result.is_a?(ActiveRecord::Relation) ? result : exec_class
  end

  def exec_public_method(relation, where_cond, args)
    relation.where(where_cond).find_each do |obj|
      args[:params].present? ? obj.public_send(args[:exec_method_name], *args[:params]) : obj.public_send(args[:exec_method_name])
    end
  end

  def exec_private_method(relation, where_cond, args)
    relation.where(where_cond).find_each do |obj|
      args[:params].present? ? obj.safe_send(args[:exec_method_name], *args[:params]) : obj.safe_send(args[:exec_method_name])
    end
  end
end
