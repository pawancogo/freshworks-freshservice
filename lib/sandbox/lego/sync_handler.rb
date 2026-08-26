# frozen_string_literal: true
module Sandbox::Lego::SyncHandler
  include Itil::BusinessObject::LegoUtil
  include Sandbox::Constants
  include Sandbox::Helper::BoMigrationHelper
  include Sandbox::Lego::Utils

  def sync_bo_entity(bo_id, entity_params, operation)
    lookup_fields = []
    if operation.eql?(:modified)
      sandbox_data = entity_params[:sandbox_data]
      last_updated_user_id = updated_by_user_id(sandbox_data)
      prod_bo = prod_bo_by_id(bo_id)
      prod_entity = Lego::LegoEntity.find(prod_bo&.lego_entity_id)
      update_prod_entity(prod_entity, entity_params, prod_bo)
    elsif operation.eql?(:added)
      sandbox_data = entity_params
      last_updated_user_id = updated_by_user_id(entity_params)
      prod_bo = Account.current.business_objects.new
      prod_bo.title = sandbox_data[:title]
      prod_bo.workspace_id = sandbox_data[:workspace_id]
      lookup_fields = remove_lookup_fields(entity_params[:fields]) if Account.current.co_lookup_field_type?
      prod_entity = create_lego_entity(entity_params, false, bo_api_name: set_and_fetch_api_name(prod_bo), workspace_id: sandbox_data[:workspace_id])
      entity_params[:fields].concat(lookup_fields) # after entity creation maintain the same diff content
      prod_bo.lego_entity_id = prod_entity.id
    end
    update_prod_bo(sandbox_data, last_updated_user_id, prod_bo)
    @bo_relationship_fields[prod_bo&.id] = lookup_fields if lookup_fields.present?
    @import_mapper_info[BUSINESS_OBJECT_MODEL.to_sym][bo_id.to_i] = prod_bo.id if operation.eql?(:added)
  end

  def update_prod_entity(prod_entity, entity_params, prod_bo = nil)
    prod_entity.title = entity_params[:sandbox_data][:title]
    prod_entity.description = entity_params[:sandbox_data][:description]
    entity_fields = handle_field_modification(entity_params)
    lookup_fields = remove_lookup_fields(entity_fields)
    @bo_relationship_fields[prod_bo&.id] = lookup_fields if lookup_fields.present?
    prod_entity.fields = entity_fields
    prod_entity.form_options = prod_entity.form_options.merge(
      entity_params.dig(:sandbox_data, :form_options)&.stringify_keys || {}
    )
    prod_entity.save
    error_messages = prod_entity.errors.messages
    Rails.logger.info("Error While updating entity:: #{error_messages} account_id:: #{Account.current.id}") if error_messages.present?
  end

  def update_prod_bo(sandbox_entity_params, last_updated_user_id, prod_bo)
    prod_bo.title = sandbox_entity_params[:title]
    prod_bo.description = sandbox_entity_params[:description]
    prod_bo.last_updated_user_id = last_updated_user_id.to_i if last_updated_user_id.present?
    prod_bo.id_field = sandbox_entity_params.dig(:form_options, :fs_identity_fields).present?
    prod_bo.save
  end

  def updated_by_user_id(sandbox_entity_params)
    last_updated_user_id = sandbox_entity_params&.delete(:last_updated_user_id)
    last_updated_user_id = @import_mapper_info[USER_MODEL.to_sym][last_updated_user_id.to_i] if last_updated_user_id.present? && @import_mapper_info.key?(USER_MODEL.to_sym) && @import_mapper_info[USER_MODEL.to_sym].key?(last_updated_user_id.to_i)
    last_updated_user_id
  end

  def handle_field_modification(entity_params)
    prod_fields = entity_params.dig(:prod_data, :fields).deep_dup
    ancestor_fields = entity_params.dig(:ancestor_data, :fields).deep_dup
    sandbox_fields = entity_params.dig(:sandbox_data, :fields).deep_dup
    new_fields = ancestor_fields.dup

    sb_deleted_fields = ancestor_fields - sandbox_fields
    new_fields = new_fields - sb_deleted_fields if sb_deleted_fields.present?

    sb_created_fields = sandbox_fields - ancestor_fields
    sb_created_fields.each { |field| field&.delete(:id) }

    new_fields.concat(sb_created_fields) if sb_created_fields.present?

    prod_deleted_fields = ancestor_fields - prod_fields
    new_fields = new_fields - prod_deleted_fields if prod_deleted_fields.present?

    prod_created_fields = prod_fields - ancestor_fields
    new_fields = new_fields.concat(prod_created_fields) if prod_created_fields.present?
    return new_fields
  end

  def sync_lego_record(bo_id, record_data, record_id)
    prod_entity_id = prod_entity_id_by_bo_id(bo_id)
    return if prod_entity_id.nil?
    prod_record = Lego::LegoRecord.where(prod_entity_id, { bo_display_id: record_id.to_i }).data.first
    prod_record.data = handle_record_modification(record_data)
    prod_record.save
    error_messages = prod_record.errors.messages
    Rails.logger.info("Error while saving lego record:: #{error_messages}, account_id:: #{Account.current.id}") if error_messages.present?
  end

  def handle_lego_modification(mod, record_id, record_operation, record_content, parent_id)
    if mod.eql?(BUSINESS_OBJECT_MODEL)
      sync_bo_entity(record_id, record_content, record_operation)
    elsif mod.eql?(OBJECT_RECORDS_MODEL)
      sync_lego_record(parent_id, record_content, record_id)
    end
  end

  def handle_lego_addition(mod, record_id, record_content, record_operation, parent_id)
    if mod.eql?(BUSINESS_OBJECT_MODEL)
      sync_bo_entity(record_id, record_content, record_operation)
    elsif mod.eql?(OBJECT_RECORDS_MODEL)
      bo_id = parent_id.to_i
      if @import_mapper_info[BUSINESS_OBJECT_MODEL.to_sym].key?(parent_id.to_i)
        bo_id = @import_mapper_info[BUSINESS_OBJECT_MODEL.to_sym][parent_id.to_i]
      end
      prod_entity_id = prod_entity_id_by_bo_id(bo_id)
      return if prod_entity_id.nil?
      sb_record_disply_id = record_content[:bo_display_id]
      # old value of record_content[:bo_display_id] will be used in BoMigrationHelper.
      # DO NOT REMOVE DEEP_DUP FOR RECORD_CONTENT.
      new_record = add_lego_record(prod_entity_id, record_content.deep_dup, false)
      @bo_record_display_id_mapper ||= {}
      @bo_record_display_id_mapper[parent_id.to_i] ||= {}
      @bo_record_display_id_mapper[parent_id.to_i][sb_record_disply_id] = new_record.data[:bo_display_id]
    end
  end

  def handle_lego_deletion(mod, record_id, parent_id)
    if mod.eql?(BUSINESS_OBJECT_MODEL)
      business_object = Account.current.business_objects.find_by(id: parent_id)
      return unless business_object
      business_object.destroy
    elsif mod.eql?(OBJECT_RECORDS_MODEL)
      prod_entity_id = prod_entity_id_by_bo_id(parent_id)
      return if prod_entity_id.nil?
      delete_record_by_display_id(prod_entity_id, record_id)
    end
  end
  # rubocop:disable Metrics/AbcSize
  def handle_record_modification(entity_params)
    ancestor_data = entity_params[:ancestor_data].except(*BO_FIELDS_CONFLICT_IGNORE)
    prod_data = entity_params[:prod_data].except(*BO_FIELDS_CONFLICT_IGNORE)
    sandbox_data = entity_params[:sandbox_data].except(*BO_FIELDS_CONFLICT_IGNORE)
    record_keys = ancestor_data.keys | prod_data.keys | sandbox_data.keys
    record_keys.each do |key|
      if entity_params[:sandbox_data][key].present? && entity_params[:prod_data][key].present?
        if entity_params[:ancestor_data][key] != entity_params[:prod_data][key]
          entity_params[:sandbox_data][key] = entity_params[:prod_data][key]
        elsif entity_params[:sandbox_data][key] != entity_params[:prod_data][key]
          entity_params[:sandbox_data][key] = entity_params[:sandbox_data][key]
        end
      elsif entity_params[:prod_data][key].present?
        entity_params[:sandbox_data][key] = entity_params[:prod_data][key]
      end
    end
    return entity_params[:sandbox_data]
  end
  # rubocop:enable Metrics/AbcSize
end
