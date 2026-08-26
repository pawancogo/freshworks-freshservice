# frozen_string_literal: true
class Cmdb::Request
  module CentralV2Methods
    extend ActiveSupport::Concern

    private

    def collect_model_changes
      @collected_model_changes ||= (
        begin
          super()
          @central_changes.merge!(asset: model_change_payload_for_asset, requestable: model_change_payload_for_requestable)
        rescue => e
          NewRelic::Agent.notice_error(e)
          @central_changes = nil
        end
        # to set `@collected_model_changes`
        # to make sure collect_model_changes executes only once
        true
      )
    end

    def requestable_entity
      @req_entity ||= (requestable_type.eql?('Catalog::RequestedItem') ? requestable.service_request : requestable)
    end

    def model_change_payload_for_asset
      key = (item_type == ::Cmdb::Request::ITEM_TYPE[:cmdb_service]) ? :services : :assets
      {
        key => {
          association_action => get_asset_hash
        }
      }
    end

    def model_change_payload_for_requestable
      {
        requestable_entity.module_type.pluralize.to_sym => {
          association_action => {
            id: requestable_entity.display_id,
            display_id: requestable_entity.display_id,
            human_display_id: requestable_entity.human_display_id,
            subject: requestable_entity.subject,
            request_id: id,
            requestable_id: requestable_entity.id,
            # This is used to identify service type in analytics.
            item_type: item_type
          }
        }
      }
    end

    def get_asset_hash
      hsh = {
        id: item.display_id,
        name: item.name
      }
      hsh.merge!(display_id: item.display_id, request_id: id) if requestable_type != 'Catalog::RequestedItem' || transaction_include_any_action?([:destroy])
      destroyed? ? hsh : [hsh]
    end

    def push_to_central_v2
      collect_model_changes
      super(requestable_central_params) if push_requestable_info_to_central? # tpcr update event
      # Platforms will ignore (Considering as duplicate) if the event_id is not unique. So, generating a new uuid for requestable
      generate_event_id
      super(asset_central_params) # asset update event
    end

    def push_requestable_info_to_central?
      (transaction_include_any_action?([:create]) && requestable_type == 'Catalog::RequestedItem') || (requestable && transaction_include_any_action?([:destroy]))
    end

    def requestable_central_params
      params = requestable_entity.collect_properties_v2
      params[:central_changes][:model_changes] = @central_changes[:asset]
      change_actor_payload(params) if system_operation
      params
    end

    def asset_central_params
      params = item.collect_properties_v2
      params[:central_changes][:model_changes] = @central_changes[:requestable] if requestable
      change_actor_payload(params) if system_operation
      params
    end

    def push_to_central_v2?
      ['Helpdesk::Ticket', 'Itil::Change', 'Itil::Release', 'Itil::Problem', 'Catalog::RequestedItem', 'Helpdesk::ArchivedDB::Ticket'].include?(requestable_type)
    end

    def change_actor_payload(params)
      system_user = Account.current.system_user_from_cache
      params[:actor_payload] = {id: system_user&.id, name: 'System', type: Enrichment::Constant::USER_TYPE}
    end

    def central_v2_target
      requestable_entity.central_v2_target
    end

    def central_v2_operation
      :update
    end
  end
end

