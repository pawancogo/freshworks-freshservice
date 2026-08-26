# frozen_string_literal: true

class RteFieldsFeature < Features::Feature
  after_commit :process_downgrade, on: :destroy

  private

  def process_downgrade
    Rails.logger.info("Downgrade rte_fields feature - enqueue RteDowngradeWorker for account #{account.id}")
    SidekiqWorker.enqueue(Catalog::RteDowngradeWorker, {})
  end
end
