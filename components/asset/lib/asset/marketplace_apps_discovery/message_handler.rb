# frozen_string_literal: true
module Asset
  module MarketplaceAppsDiscovery
    class MessageHandler < BaseWorker
      sidekiq_options queue: :mkp_apps_discovery_data_processor, retry: 3

      def perform(args)
        begin
          Rails.logger.info "Asset::MarketplaceAppsDiscovery::MessageHandler ::::::::: MessageHandler initiated"
          @message = Asset::MarketplaceAppsDiscovery::Message.new(read_s3_payload(args[:msg_path]))
          @payload_type = message.metadata.payload_type
          return unless message.metadata.valid?
          process_assets_payload
        rescue => ex
          Rails.logger.error("Errored while performing tanium message ::#{ex}")
        end
      end

      attr_reader :message, :payload_type

      private

      def process_assets_payload
        @success_count = 0
        @total_count = message.payload.data_count
        process_serial_number
        message.payload.data.each do |val|
          begin
            asset_payload = preprocess_asset_payload(val[0][:data])
            validated_payload = validate_asset_payload(asset_payload)
            next unless validated_payload
            get_ci_from_serial_number(validated_payload[:level_field_attributes][ci_type_fields[:default_serial_number]]) if validated_payload[:level_field_attributes][ci_type_fields[:default_serial_number]]
            success = process_asset_payload(validated_payload)
            @success_count += 1 if success
          rescue => ex
            Rails.logger.error("Errored while creating tanium asset ::#{ex}")
          end
        end
      ensure
        push_sync_status if message.metadata.is_sync_status_enabled
      end

      def process_serial_number
        serial_nos = message.payload.data.map do |val|
          RailsFullSanitizer.sanitize(val[0][:data][:level_field_attributes][ci_type_fields[:default_serial_number]])
        end
        join_conditions = 'inner join cmdb_ci_level_0_fields on cmdb_config_items.id = cmdb_ci_level_0_fields.config_item_id and cmdb_config_items.account_id = cmdb_ci_level_0_fields.account_id'
        @cis = Account.current.config_items.joins(join_conditions).where('cmdb_ci_level_0_fields.string_ci_02 in (?)', serial_nos)
      end

      def push_sync_status
        properties = message.metadata.instance_variable_get(:@metadata).dup
        properties[:total_count] = @total_count
        properties[:success_count] = @success_count
        properties[:failure_count] = @total_count - @success_count
        Asset::MarketplaceAppsDiscovery::SyncStatus.push_sync_status(properties)
      end

      def validate_asset_payload(payload)
        validator_error_msg = message.payload.valid?(payload_validation_args(payload))
        return payload if validator_error_msg.nil?
        invalid_fields = validator_error_msg.map { |erro_msgs| erro_msgs.attribute }
        invalid_fields.each do |field|
          payload.key?(field) ? payload.delete(field) : payload[:level_field_attributes].delete(field)
        end
        return false if payload[:level_field_attributes][ci_type_fields[:default_serial_number]].blank? || payload[:name].blank?
        payload
      end

      def ci_type
        @ci_type ||= Cmdb::CiType.computer
      end

      def ci_type_fields
        @ci_type_fields ||= ci_type.path_field_objs.each_with_object({}) do |field, hsh|
          hsh[field.field_type.to_sym] = field.name.to_sym
        end
      end

      def preprocess_asset_payload(asset_payload)
        args = {
          account: Account.current,
          payload: asset_payload,
          ci_type: ci_type,
          ci_type_fields: ci_type_fields
        }
        Asset::MarketplaceAppsDiscovery::AssetDataPreProcessor.new(args).perform
      end

      def get_ci_from_serial_number(serial_number)
        @ci = @cis.find { |ci| ci.serial_number == serial_number }
      end

      def process_asset_payload(preprocessed_asset_payload)
        args = {
          account: Account.current,
          payload_type: payload_type,
          payload: preprocessed_asset_payload,
          serial_numer_field_name: serial_number_field_from_cache.name,
          asset_state_field_name: asset_state_field_from_cache.name,
          ci: @ci
        }
        Asset::MarketplaceAppsDiscovery::AssetDataProcessor.new(args).perform
      end

      def payload_validation_args(preprocessed_asset_payload)
        args = {
          payload_type: payload_type,
          computer_fields: computer_fields,
        }
        args.merge!(preprocessed_asset_payload)
      end

      def computer_fields
        @computer_fields ||= Cmdb::CiType.computer.path_field_objs
      end

      def serial_number_field_from_cache
        Account.current.cmdb_fields_from_cache[:default_serial_number]
      end

      def asset_state_field_from_cache
        Account.current.cmdb_fields_from_cache[:default_asset_state]
      end

      def read_s3_payload(s3_path)
        JSON.parse(CloudAdapter::Storage.read(s3_path, S3_CONFIG[:temp_bucket])).deep_symbolize_keys!
      end
    end
  end
end
