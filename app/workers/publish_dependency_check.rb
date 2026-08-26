# frozen_string_literal: true

class PublishDependencyCheck < BaseWorker
  sidekiq_options queue: :publish_dependency_check

  MAX_REQUEUE_COUNT = 3.freeze

  # It is used for to check dependency values before publishing to central
  # The model should implemented publish_dependency_resolved? method as public method and we are using public_send to invoke this check
  # if dependency check not satisfied It will requeue this job again to it self
  # if dependency check satisfied or requeue count more than MAX_REQUEUE_COUNT then it will queue to FreshPipe worker for publish
  def perform(args)
    args.deep_symbolize_keys!
    record_id = args.dig(:params, :central_properties, :id)
    target_model = args.dig(:params, :class_name)&.safe_constantize
    publish_to_central?(record_id, target_model, args) ? push_to_fresh_pipe(args) : re_queue_job(args)
  rescue ActiveRecord::RecordNotFound
    Rails.logger.error("Record not found while performing dependency check for account_id #{Account.current.id} record id #{record_id} and target model #{target_model}")
  end

  private

  def publish_to_central?(record_id, target_model, args)
    return true unless record_id.present? && valid_target_model?(target_model) && args[:requeue_count].to_i < MAX_REQUEUE_COUNT
    record = target_model.where('account_id=?', Account.current.id).find_by!(id: record_id)
    record.public_send(:publish_dependency_resolved?, args[:check_publish_dependency])
  end

  def push_to_fresh_pipe(payload)
    # cleaning unwanted properties from payload before enqueue to FreshPipe
    payload.delete(:requeue_count)
    payload.delete(:check_publish_dependency)
    payload.delete(:dependency_retry_delay)
    LoadBalancedSidekiqWorker.enqueue(FreshPipe, payload)
  end

  def re_queue_job(payload)
    retry_in_seconds = payload[:dependency_retry_delay] || 60
    SidekiqWorker.enqueue_in(retry_in_seconds.seconds, PublishDependencyCheck, payload.merge(requeue_count: payload[:requeue_count].to_i + 1))
  end

  def valid_target_model?(target_model)
    target_model && target_model.public_method_defined?(:publish_dependency_resolved?)
  end
end
