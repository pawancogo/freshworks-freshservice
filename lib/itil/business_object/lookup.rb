# frozen_string_literal: true
module Itil::BusinessObject::Lookup
  include Itil::BusinessObject::BoConstants
  include Itil::BusinessObject::LegoUtil

  def list_of_asset(ids, field_map = nil)
    query_data = curr_account.config_items.active.select(:id, :name).where(id: ids)
    key_val_format(query_data, field_map)
  end

  def list_of_requester(ids, field_map = nil)
    query_data = curr_account.users.select(:id, :name, :last_name, :email).where(id: ids)
    key_val_format(query_data, field_map)
  end

  def list_of_agent(ids, field_map = nil)
    query_data = curr_account.technicians.select(:id, :name, :last_name, :email).where(id: ids)
    key_val_format(query_data, field_map)
  end

  def list_of_department(ids, field_map = nil)
    query_data = curr_account.departments.select(:id, :name).where(id: ids)
    key_val_format(query_data, field_map)
  end

  def list_of_service_item(ids, field_map = nil)
    query_data = curr_account.catalog_items.select(:id, :name).where(id: ids)
    key_val_format(query_data, field_map)
  end

  def list_of_group(ids, field_map = nil)
    query_data = curr_account.groups.select(:id, :name).where(id: ids)
    key_val_format(query_data, field_map)
  end

  def list_of_cab(ids, field_map = nil)
    query_data = curr_account.cabs.select(:id, :name).where(id: ids)
    key_val_format(query_data, field_map)
  end

  def list_of_location(ids, field_map = nil)
    query_data = curr_account.cmdb_locations.select(:id, :name).where(id: ids)
    key_val_format(query_data, field_map)
  end

  # rubocop:disable Metrics/AbcSize
  def list_of_custom_object(business_object_lookup, field_map = {}, new_lookup_type = false)
    # target bo_id, target bo records
    bo_id_val = {}
    boid_fieldname = {}

    business_object_lookup[:field_name].each do |field_name, bo_id|
      boid_fieldname[bo_id] ||= []
      boid_fieldname[bo_id] << field_name
    end
    bo_id_entity = Account.current.business_objects.where(id: business_object_lookup[:rec_ids]&.keys).pluck(:id, :lego_entity_id).to_h
    boid_identity_field = {}
    bo_id_entity.each do |bo_id, entity_id|
      lego_entity = load_entity(entity_id)
      boid_identity_field[bo_id] = fetch_entity_id_field(lego_entity)
    end
    business_object_lookup[:rec_ids].each do |bo_id, record_ids|
      entity_id = bo_id_entity[bo_id.to_i]
      if entity_id.present? && record_ids.present?
        record_ids.uniq!
        identity_field_name = boid_identity_field[bo_id.to_i]&.to_sym
        Rails.logger.info("Lookup to another CO count for account: #{Account.current.id} bo_id: #{bo_id} entity_id: #{entity_id} count: #{record_ids.length}")
        record_ids.each_slice(LEGO_MAX_PAGE_SIZE) do |ids|
          records_list = lego_records_by_ids(entity_id, ids, identity_field_name, new_lookup_type)
          map_lego_records_display_id(records_list, bo_id, bo_id_val, boid_fieldname, identity_field_name, field_map)
        end
      end
    end
    bo_id_val
  end
  # rubocop:enable Metrics/AbcSize

  def key_val_format(query_data, field_map = nil)
    return format_val(query_data, field_map) if field_map.present?
    response_data = {}
    query_data.each do |data, _i|
      response_data[data.id] = { value: CGI.unescapeHTML(data.name) }
      response_data[data.id].merge!({ email: data.email }) if data.class.to_s.eql?('User')
    end
    response_data
  end

  def format_val(query_data, field_map)
    field_map.each do |field, id|
      res = query_data.detect { |data| data.id == id.to_i }
      next unless res.present?
      field_map[field] = (field.to_s.ends_with?('_email') ? res.email : res.name)
    end
    field_map
  end

  private

  def curr_account
    Account.current
  end

  def lego_records_by_ids(entity_id, record_ids, identity_field_name, new_lookup_type)
    (Account.current.co_lookup_field_type? && new_lookup_type) ? load_records_by_lego_display_id(entity_id, record_ids, ['bo_display_id', identity_field_name]) : fetch_paginated_lego_records(entity_id, nil, { bo_display_id: record_ids, page_size: LEGO_MAX_PAGE_SIZE })
  end

  def map_lego_records_display_id(records_list, bo_id, bo_id_val, boid_fieldname, identity_field_name, field_map)
    records_list.data.each do |lego_record|
      boid_fieldname[bo_id].each do |field_name|
        bo_id_val[field_name.to_sym] ||= {}
        bo_id_val[field_name.to_sym][lego_record.data[:bo_display_id]] = lego_record.data[identity_field_name]
        field_map[field_name.to_sym][lego_record.id] = lego_record.data[:bo_display_id] unless field_map[field_name.to_sym].nil?
      end
    end
  end
end
