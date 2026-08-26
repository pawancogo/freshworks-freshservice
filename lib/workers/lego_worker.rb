# frozen_string_literal: true
class Workers::LegoWorker < BaseWorker
  include Itil::BusinessObject::LegoUtil
  sidekiq_options queue: :lego_worker

  def perform(args)
    delete_lego_records(args[:entity_id], args[:record_ids])
  end
end
