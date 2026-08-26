# frozen_string_literal: true
class UpdateRecordsInBatches < BaseWorker
  sidekiq_options queue: :scripts, retry: 3
  def perform(args)
    @args = args.deep_symbolize_keys
    current_tenant.safe_send(association_name).update_all_in_batches(@args[:updates_hash], @args[:conditions])
    # introduce a method if central push is needed.
  end

  def current_tenant
    @current_tenant ||=
      if @args[:current_tenant][:class] == 'Workspace'.freeze
        Account.current.workspaces.find(@args[:current_tenant][:id]).make_current
      else
        Account.current
      end
  end

  def association_name
    raise 'Not Implemented'
  end
end
