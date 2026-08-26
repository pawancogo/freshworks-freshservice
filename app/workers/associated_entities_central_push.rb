# frozen_string_literal: true

class AssociatedEntitiesCentralPush < BaseWorker
  sidekiq_options queue: :associations_central_sync

  def perform(args)
    begin
      args = HashWithIndifferentAccess.new(args)
      exec_class = Object.const_get(args[:klass_name])
      args[:options] ||= {}
      where_cond = args.dig(:options, :conditions)
      joins = args.dig(:options, :joins)
      exec_class.joins(joins).where(where_cond).find_each { |record| record.safe_send(args[:exec_method_name]) }
    rescue => e
      Rails.logger.error("Error while Updating #{exec_class} for account_id:  #{Account.current.id} - #{e.message} at #{e.backtrace.first}")
    end
  end
end
