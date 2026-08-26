# frozen_string_literal: true
class Cmdb::UpdateAssetAssociationFilterViews < BaseWorker
  sidekiq_options queue: :update_asset_association_filter_views, retry: 2

  def perform(args = {})
    ids_to_be_removed = args[:ids_to_be_removed]
    begin
      Cmdb::AssetAssociationConfigFields.remove_type_fields_from_agent_personalisations(ids_to_be_removed)
    rescue => e
      Rails.logger.error("Error while Updating cmdb Personalised column in bulk - #{e.message} at #{e.backtrace.first}")
      NewRelic::Agent.notice_error(e)
      raise e
    end
  end
end
