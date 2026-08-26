# frozen_string_literal: true
module InstanceManagement
  module Core
    module Helpers
      module BoReferredEntity
        include InstanceManagement::Modules::Helpers::BusinessObjectsHelper

        private

        def export_bo_referred_entity(config_set)
          Account.current.workspaces_from_cache.each do |workspace|
            workspace.make_current
            @requester_fields = []
            @bo_asset_fields = []
            @bo_copyable_requester_ids = []
            @bo_copyable_asset_ids = []
            Workspace.current.ws_business_objects.each do |business_object|
             lego_entity = load_entity(business_object.lego_entity_id)
             requester_asset_fields(lego_entity)
             referred_requester_assets(business_object)
           end
            export_bo_requesters(config_set)
            export_bo_assets(config_set)
          end
        end

        def export_bo_requesters(config_set)
          users = Account.current.users.contacts.where(id: @bo_copyable_requester_ids.uniq.compact)
          config_set.bulk_save_items(prepare_bo_config_set_items(config_set, users, :global, :UserConfiguration, :User))
        end

        def export_bo_assets(config_set)
          assets = Workspace.current.config_items.where(id: @bo_copyable_asset_ids.uniq.compact, deleted: false, disabled: false)
          config_set.bulk_save_items(prepare_bo_config_set_items(config_set, assets, Workspace.current.api_name, :AssetConfiguration, 'Cmdb::ConfigItem'))
        end

        def prepare_bo_config_set_items(config_set, configs, workspace_api_name, module_type, entity_type)
          config_set_items = []
          configs.each do |config|

            config_set_items << InstanceManagement::ConfigSetItem.new(
              config_set_id: config_set.id,
              entity_api_name: config.api_name,
              module_type: module_type,
              entity_type: entity_type,
              title: config.try(:configuration_label) || config.try(:name) || config.try(:label) || config.try(:title),
              workspace_api_name: workspace_api_name
            )

          end
          config_set_items
        end

        def referred_requester_assets(business_object)
          begin
            next_page_link = nil

            loop do
              records_entity = business_object.fetch_paginated_lego_records(business_object.lego_entity_id, next_page_link, { page_size: 100, bo_public_api: true })
              next_page_link = records_entity.links.dig('next', 'href')

              lego_records = records_entity.data.map { |record| record.data }
              lego_records.each do |record|
                record.each do |key, val|
                  next if val.blank?
                  @bo_copyable_requester_ids << val if @requester_fields.include?(key.to_s)
                  @bo_copyable_asset_ids << val.to_i if @bo_asset_fields.include?(key.to_s)
                end
              end

              break if next_page_link.blank?
            end

          rescue => e
            Rails.logger.info("Expection while exporting records - #{e.message} - backtrace - #{e.backtrace.join('\n')}")
          end
        end

        def requester_asset_fields(lego_entity)
          lego_entity.fields.each do |field|
            if (field.type.eql?(FIELD_TYPES[:auto_complete]) || field.type.eql?(FIELD_TYPES[:relationship])) && field.field_options['field_type'].eql?(FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s) && !field.deleted
              @requester_fields.push(field.name) if field.field_options['source_id'].eql?(LOOKUP_ID_BY_NAME[:requester].to_s)
              @bo_asset_fields.push(field.name) if field.field_options['source_id'].eql?(LOOKUP_ID_BY_NAME[:asset].to_s)
            end
          end
          Rails.logger.error "requester_asset_fields- #{@requester_fields.inspect}, #{@bo_asset_fields.inspect}"
        end
      end
    end
  end
end
