# frozen_string_literal: true
class Asset::CloudDiscovery::RelationsDataProcessor < BaseWorker
  sidekiq_options queue: :cloud_discovery_asset_data_processor, retry: 3
  include Asset::CloudDiscovery::CloudDiscoveryUtilities

  def initialize
    @relation_type_ids = nil
    # @log_string = nil
    @properties = nil
  end

  def perform(args)
    message = Asset::CloudDiscovery::Message.new(args)
    Rails.logger.info("#{message.log_string}, class=relations_data_processor, method=perform, message=Starting to process relations payload..")
    Rails.logger.info("#{message.log_string}, class=relations_data_processor, method=perform, message=Relations payload is empty") && return if message.payload.data.empty?
    before_relations_processing(message)
    @relation_type_ids = fetch_relation_type_ids({})
    put_trace_id(message.metadata.trace_id)
    process_relations(message.payload)
    Rails.logger.info("#{@properties.log_string}, class=relations_data_processor, method=perform, message=Finished processing relations payload, success_count=#{@properties.success_count}, failure_count=#{@properties.failure_count}")
  ensure
    Rails.logger.error("message=payload properties are empty, trace_id=#{args.dig(:msg, :metadata, :trace_id)}, account_id=#{Account.current.id}, class=assets_data_processor, method=perform, payload_id=#{args.dig(:msg, :metadata, :payload_id)}, payload_type=#{args.dig(:msg, :metadata, :payload_type)}, sub_category=#{args.dig(:msg, :metadata, :sub_category)}, payload=#{args}") if @properties.nil?
    unless @properties.nil?
      Asset::CloudDiscovery::SyncStatus.push_sync_status(@properties) if message.metadata.is_sync_status_enabled
    end
    Rails.logger.info("trace_id=#{args.dig(:msg, :metadata, :trace_id)}, account_id=#{Account.current.id}, class=relations_data_processor, method=perform, message=sync status payload sent, payload_id=#{args.dig(:msg, :metadata, :payload_id)}, payload_type=#{args.dig(:msg, :metadata, :payload_type)}, sub_category=#{args.dig(:msg, :metadata, :sub_category)}")
  end

  private

  # Process relations: Check if relation is present for assets
  def process_relations (payload)
    payload.data.each do |relation|
      begin
        source_asset = get_asset(relation[:parent][:id], relation[:parent][:type])
        if source_asset.blank? # Increment failure count
          relation[:child].size.times do
            increment_success_failure(false)
          end
          @properties.errors << generate_error_hash("parent asset '#{relation[:parent][:id]}' does not exist in CMDB")
          next
        end
        process_target_objects(relation, source_asset) unless source_asset.nil?
      rescue => processing_exception
        Rails.logger.error("#{@properties.log_string}, class=relations_data_processor, method=process_relations, exception_message=#{processing_exception.message}, exception_backtrace=#{processing_exception.backtrace.take(20)}")
      end
    end
  end

  # Process target objects for processing asset relationships
  def process_target_objects (relation, source_asset)
    begin
      Rails.logger.info("#{@properties.log_string}, class=relations_data_processor, method=process_target_objects, message=Processing target objects relation payload: #{relation}. Source asset is #{source_asset}")
      relation_type_id = get_relation_type_id(relation)
      create_relation source_asset, relation[:child], relation_type_id
    rescue => exception
      Rails.logger.error("#{@properties.log_string}, class=relations_data_processor, method=process_target_objects, message=Exception occurred while processing relations, parent_asset_id=#{source_asset.id}, parent_asset_name=#{source_asset.name}, exception_message=#{exception.message}, exception_backtrace=#{exception.backtrace.take(20)}")
    end
  end

  def get_relation_type_id(relation)
    @relation_type_ids["#{relation[:forward_relation].parameterize.underscore}-#{relation[:backward_relation].parameterize.underscore}"]
  end

  def create_relation (source_asset, target_objects, relation_type_id)
    child_assets = get_assets(target_objects)
    validate_child_assets(child_assets, target_objects)
    Rails.logger.info("#{@properties.log_string}, message=fetched child assets to build relation, child_assets=#{child_assets}")
    RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[get_source(@properties.entity_provider)]
    child_assets.each do |target_asset|
      begin
        source_asset.ci_relationships.create!(secondary: target_asset, relationship_id: relation_type_id, is_manual: false, sync_trace_id: nil)
        Rails.logger.info("#{@properties.log_string}, class=relations_data_processor, method=create_relation, message=created relation, parent_asset_name=#{source_asset.name}(ID:#{source_asset.id}),  child_asset_name=#{target_asset.name}(ID:#{target_asset.id})")
        increment_success_failure(true)
      rescue => e
        if e.message.include? 'Primary Association already exists'
          Rails.logger.info("#{@properties.log_string}, class=relations_data_processor, method=create_relation, message=relation already exists")
          increment_success_failure(true)
          source_asset.ci_relationships.where("secondary_id = ? AND relationship_id = ? AND is_manual = false AND secondary_type='Cmdb::ConfigItem'", target_asset.id, relation_type_id).first.update!(sync_trace_id: nil)
        else
          Rails.logger.error("#{@properties.log_string}, class=relations_data_processor, method=create_relation, message=exception occurred while creating relation, parent_asset_name=#{source_asset.name}(ID:#{source_asset.id}), child_asset_name=#{target_asset.name}(ID:#{target_asset.id}), exception_message=#{e.message}, exception_backtrace=#{e.backtrace.take(20)}")
          increment_success_failure(false)
          @properties.errors << { code: 'relation_error', parent_asset_name: source_asset.name, parent_asset_id: source_asset.id, child_asset_name: target_asset.name, child_asset_id: target_asset.id, failure_cause: e.message }
        end
      end
    end
  end

  def before_relations_processing(message)
    @properties = Asset::CloudDiscovery::Properties.new(message.metadata)
    @properties.total_count = get_relations_total_count(message.payload.data)
    @properties.log_string += ", total_count=#{@properties.total_count}"
  end

  def generate_error_hash(failure_cause)
    { code: 'relation_error', failure_cause: failure_cause }
  end

  def get_absent_child_assets(db_child_assets, target_payload_objects)
    target_payload_objects.map { |payload_assets| payload_assets[:id].downcase } - db_child_assets.map do |db_asset|
      if write_to_hardware? && (Cmdb::CmdbConstants::CI_TYPES[:hardware]).eql?(db_asset.roots_ref_id)
        db_asset.cmdb_ci_level_1_field.string_ci_51.downcase
      else
        db_asset.cmdb_ci_level_1_field.string_ci_50.downcase
      end
    end
  end

  def validate_child_assets(child_assets, target_objects)
    if child_assets.size.zero?
      handle_absent_child_assets(child_assets, target_objects)
    elsif child_assets.size > 0 # This condition will ensure error is not pushed twice
      absent_child_assets = get_absent_child_assets(child_assets, target_objects)
      handle_missing_child_assets(absent_child_assets) unless absent_child_assets.size.zero?
    end
  end

  def handle_absent_child_assets(child_assets, target_objects)
    return unless child_assets.size.zero?
    # Increment failure count if child assets not found in database
    Rails.logger.info("#{@properties.log_string}, message=absent child assets found, absent_assets=#{target_objects}")
    target_objects.size.times do |index|
      increment_success_failure(false)
      @properties.errors << generate_error_hash("absent child asset '#{target_objects[index][:id]}' does not exist in CMDB")
    end
  end

  def handle_missing_child_assets(absent_child_assets)
    Rails.logger.info("#{@properties.log_string}, message=missing child assets found, missing_assets=#{absent_child_assets}")
    absent_child_assets.size.times do |index|
      increment_success_failure(false)
      @properties.errors << generate_error_hash("missing child asset '#{absent_child_assets[index]}' does not exist in CMDB")
    end
  end
end
