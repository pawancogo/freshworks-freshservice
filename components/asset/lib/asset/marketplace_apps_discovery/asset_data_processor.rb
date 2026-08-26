# frozen_string_literal: true
module Asset
  module MarketplaceAppsDiscovery
    class AssetDataProcessor
      include Cmdb::CmdbHelper

      attr_reader :account, :payload_type, :payload, :device_sno, :device_name, :model, :application_list

      def initialize(args)
        @account = args[:account]
        @payload_type = args[:payload_type]
        @payload = args[:payload]
        @serial_numer_field_name = args[:serial_numer_field_name]
        @asset_state_field_name = args[:asset_state_field_name]
        @ci = args[:ci]
        @device_name = payload[:name]
        initialize_software_data
        @payload[:level_field_attributes].stringify_keys!
      end

      def perform
        select_ci_type
        set_source_asset_ids
        success = @ci ? update_asset : build_asset
        process_software_info
        success
      end

      private

      def set_primary_workspace
        @ci.workspace = Workspace.primary_workspace
      end

      def set_source_asset_ids
        return if payload[:id].blank?
        payload[:mkp_app_ids] = { tanium_id: payload[:id] }
        payload.except!(:id) # this id is tanium asset id so we are removing it
      end

      def initialize_software_data
        @application_list = payload.delete(:applications)
        @application_list = @application_list.map do |h|
          {
            softwareName: h[:name].chomp('.app'),
            softwareVersion: h[:version] ? h[:version] : '',
            softwareLocation: h[:path] ? h[:path] : ''
          }
        end
        @application_list
      end

      def select_ci_type
        @ci_type ||= Cmdb::CiType.computer
      end

      def process_software_info
        Cmdb::Discovery::InstalledApplicationsUpsert.call(@ci, { Softwares: { applications: @application_list }}, true) if @application_list.present?
      end

      def build_asset
        @ci = @ci_type.config_items.build(payload)
        %w(author_type from_discovery assigned_on updated_by asset_state primary_workspace).each do |field_name|
          safe_send("set_#{field_name}")
        end
        @ci.save!
      end

      def update_asset
        set_asset_state
        @ci.update(payload.compact!)
      end

      # The asset state needs to be a whole number. We've got two ways to set the asset state for updates and creations.
      def set_asset_state
        if  @ci.new_record?
          @ci.level_field_attributes[@asset_state_field_name] = get_ci_state
        else
          payload[:level_field_attributes][@asset_state_field_name] = (payload[:level_field_attributes][@asset_state_field_name] ? get_asset_state_field_name : get_ci_state)
        end
      end

      def get_ci_state
        @ci.user_id.blank? ? Cmdb::CmdbHelper::IN_STOCK : Cmdb::CmdbHelper::IN_USE
      end

      def get_asset_state_field_name
        account.ci_asset_states.find_by(name: payload[:level_field_attributes][@asset_state_field_name]).state_id
      end

      def set_author_type
        @ci.author_type = Cmdb::CmdbHelper::TANIUM_AUTHOR
      end

      def set_from_discovery
        @ci.from_discovery = true
      end

      def set_assigned_on
        @ci.assigned_on_date, @ci.assigned_on_time = Time.zone.today, Time.zone.now.beginning_of_minute unless @ci.assigned_on
      end

      def set_updated_by
        @ci.last_updated_source = Cmdb::CmdbHelper::TANIUM_AUTHOR
      end
    end
  end
end
