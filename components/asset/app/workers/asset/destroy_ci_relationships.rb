# frozen_string_literal: true
class Asset::DestroyCiRelationships < BaseWorker
  sidekiq_options queue: :destroy_cmdb_config_items

  def perform(args)
    begin
      args = HashWithIndifferentAccess.new(args)
      @account = Account.current
      set_current_user(args)
      @err_from_central_push = false
      args[:deleted_at] = Time.parse(args[:deleted_at]) # args[:deleted_at] is of type string, so converting to time data-type
      relationships = @account.ci_relationships.unscoped.where(deleted: true, account_id: @account.id, updated_at: args[:deleted_at])
      @rel_ids = relationships.map(&:id)
      @channel_api = args[:channel_api]
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::DEVICE_42_AUTHOR] if @channel_api
      construct_rel_central_payload(relationships)
      relationships.delete_all
      push_deleted_relationships_to_central
    rescue => e
      NewRelic::Agent.notice_error(e, { description: 'Error while deleting ci relationships in bulk and pushing data to central', message: "#{e.backtrace.join("\n")}", account_id: @account.id} )
      Rails.logger.error "Error while deleting ci relationships in bulk. message: #{e}. account_id: #{@account.id}" unless @err_from_central_push
    end
  end

  private

  def construct_rel_central_payload(ci_relationships)
    @rel_data = ci_relationships.each_with_object({}) do |relationship, hsh|
      relationship.set_actor if @channel_api
      relationship.from_destroy_worker = true
      hsh["central_payload_#{relationship.id}"] = relationship.collect_properties_v2
      hsh["uuid_#{relationship.id}"] = relationship.event_uuid || relationship.generate_event_id
    end
  end

  def push_deleted_relationships_to_central
    begin
      @rel_ids.each do |id|
        central_push_obj = FreshpipeServices::PushToCentral.new(nil)
        central_payload = @rel_data["central_payload_#{id}"]
        central_payload.merge!(event_uuid: @rel_data["uuid_#{id}"])
        central_push_obj.perform(central_payload)
      end
    rescue => e
      Rails.logger.error "Error in pushing ci_relationships destroy record to central for account - #{@account.id} : #{e}"
      @err_from_central_push = true
      raise e
    end
  end
end
