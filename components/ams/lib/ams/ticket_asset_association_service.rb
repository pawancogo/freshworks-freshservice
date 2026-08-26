# frozen_string_literal: true

module Ams
  class TicketAssetAssociationService < ApplicationService
    def initialize(ticket:, params:)
      @current_account = ::Account.current
      @ticket = ticket
      @params = params || {}
      @integration_asset_id = @params[:id]
      @hostname = @params[:hostname]
      @ci_category = @params[:ci_category]
    end

    def call
      params[:detach] ? detach_assets : attach_assets
      # TODO: optimize here: ticket save should happen only if there is any change made to/via tickets.
      cache_event_info
      ticket.save!
    end

    private

    attr_reader :current_account, :ticket, :params, :hostname, :integration_asset_id, :ci_category

    def detach_assets
      detach_impacted_services
      detach_asset_by_hostname unless Account.current.itam_powered_from_device42?
    end

    def attach_assets
      attach_asset_by_hostname unless Account.current.itam_powered_from_device42?
      Account.current.itam_powered_from_device42? ? attach_ci_by_id : attach_impacted_services
    end

    def attach_asset_by_hostname
      return if (asset = ::Ams::ResourceAssetService.call(resource: params[:hostname])).blank?
      cmdb_req_params = { 'item_ids' => Array(asset.id), 'added_by' => Cmdb::Request::ADDED_BY[:alert_management] }
      ticket.assign_attributes(cmdb_requests_attributes: cmdb_req_params)
    end

    def attach_ci_by_id
      itam_req_params = { "#{ci_category}_ids": Array(integration_asset_id), type: Itam::Cmdb::Request::ITEM_TYPE[ci_category.pluralize.to_sym], added_by: Itam::Cmdb::Request::ADDED_BY[:alert_management] }
      ticket.assign_attributes(device42_cmdb_requests_attributes: itam_req_params)
    end

    def attach_impacted_services
      return unless update_asset?
      asset_ids = fetch_services
      return if asset_ids.blank?
      cmdb_req_params = { 'item_ids' => asset_ids, 'cmdb_request_type' => 'service', 'added_by' => Cmdb::Request::ADDED_BY[:alert_management] }
      ticket.assign_attributes(cmdb_requests_attributes: cmdb_req_params)
    end

    def detach_impacted_services
      return unless update_asset?
      if Account.current.itam_powered_from_device42?
        ticket.cmdb_requests.alert_management_cis.find_by(item_id: integration_asset_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[ci_category.pluralize.to_sym])&.destroy
      else
        ticket.cmdb_impacted_services.where(item_id: fetch_services).find_each(batch_size: 300) { |request| request.destroy }
      end
    end

    # conscious call taken that while destroy the asset find order in function 'asset_by_hostname'
    # is not followed and it will delete the first asset matching the below criteria.
    def detach_asset_by_hostname
      return if hostname.blank?

      ticket.cmdb_requests.includes(item: [:cmdb_ci_level_1_field, :cmdb_ci_level_2_field]).each do |request|
        next unless (item = request.item)

        if(request.added_by_alert_management? && (item.name.eql?(hostname) || item.hostname.eql?(hostname) ||
          # checking aws_instance name and hostname
          item.cmdb_ci_level_2_field&.string_ci_01.eql?(hostname) || item.cmdb_ci_level_2_field&.string_ci_02.eql?(hostname)))

          request.destroy
          break
        end
      end
    end

    def fetch_services
      current_account.config_items.services.active.where(display_id: integration_asset_id).select(:id).map(&:id)
    end

    def update_asset?
      service_awareness_enabled? && integration_asset_id.present?
    end

    def service_awareness_enabled?
      @sa_enabled ||= current_account.features_included?(:service_awareness)
    end

    def build_health_status_event_info
      params[:alert]
    end

    def cache_event_info
      RequestStore.store['health_status_event_info'] = build_health_status_event_info
    end
  end
end
