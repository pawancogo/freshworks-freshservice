# frozen_string_literal: true
class BusinessObjectDelegator < BaseDelegator

  include Itil::BusinessObject::LegoUtil
  include Itil::BusinessObject::BoConstants

  validate :name_uniqueness, :check_bo_field_limit
  validate :check_bo_limit, if: -> { @action.to_sym.eql?(:create) }
  validate :identity_field, :mandatory_validation, if: -> { (Account.current.ticket_custom_lookup? || Account.current.custom_lookup_supported_for?(:change)) && @entity_hash.dig(:form_options, :fs_identity_fields).present? }
  validate :validate_shared_fields_flag,  if: -> { @entity_fields.present? }

  def initialize(record, params)
    super(record)
    @entity_hash = params[:business_object]
    @entity_fields = params[:business_object][:fields]
    @action = params[:action]
    @title = params[:title] || title
    @scoper = params[:scoper]
  end

  private

  def name_uniqueness
    return unless @scoper.where.not(id: id).exists?(title: @title.strip)
    errors.add(:business_object, code: 'duplicate_value', message: I18n.t('admin.business_object.title_taken'))
  end

  def check_bo_limit
    custom_object_size = Account.current.business_objects.size
    custom_object_size = (custom_object_size + 1)
    return unless custom_object_size > CUSTOM_OBJECT_LIMIT
    errors.add(:business_object, code: 'max_bo_limit_exceed', message: I18n.t('admin.business_object.bo_max_limit'))
  end

  def check_bo_field_limit
    fields_count = {}
    max_field_type = []
    filterable_field_count = 0
    @entity_fields.each do |entity_field|
      next unless entity_field[:visible]
      filterable_field_count = get_fields_count(fields_count, entity_field, filterable_field_count)
    end
    filterable_field_limit_exceeded = filterable_field_count + BO_DEFAUT_FIELD_LIMIT > FILTERABLE_FIELD_LIMIT
    filterable_field_limit_exceeded ? errors.add(:business_object, code: 'max_bo_field_limit_exceed', message: I18n.t('admin.business_object.bo_overall_field_max_limit')) : check_limit(fields_count, max_field_type)
  end

  def check_limit(fields_count, max_field_type)
    fields_count.each do |field_type, field_count|
      max_field_type << field_type && break if field_count > (BO_CUSTOM_FIELD_LIMIT[field_type.to_sym])
    end
    errors.add(:business_object, message: I18n.t('admin.business_object.bo_field_max_limit', field_type: CUSTOM_FIELD_TYPE_NAMES[max_field_type.first.to_sym]), code: 'max_bo_field_limit_exceed') if max_field_type.present?
  end

  def identity_field
    lego_entity = load_entity(lego_entity_id)
    identity_field = fetch_entity_id_field(lego_entity)
    return if identity_field.blank? || identity_field.eql?(@entity_hash.dig(:form_options, :fs_identity_fields))
    errors.add(:business_object, code: 'duplicate_identity_value', message: I18n.t('admin.business_object.identity_field'))
  end
  def mandatory_validation
    @entity_hash[:fields].each do |field|
      next if !(field[:visible] && field[:name].eql?(@entity_hash.dig(:form_options, :fs_identity_fields)))
      errors.add(:business_object, code: 'identity_value_mandatory', message: I18n.t('admin.business_object.mandatory_field')) and return unless field[:required]
    end
  end

  def get_fields_count(fields_count, entity_field, filterable_field_count)
    entity_field_type = entity_field[:type]
    filterable_field_count += 1 unless entity_field[:type].eql?('PARAGRAPH') || entity_field_type.eql?('SECTION')
    if entity_field_type.eql?('SECTION')
      fields_count['AUTO_COMPLETE'] = fields_count['AUTO_COMPLETE'].to_i + 3 # every SECTION field can have 3 AUTO_COMPLETE fields
      filterable_field_count += 3
    elsif entity_field_type.eql?('AUTO_COMPLETE')
      entity_field_type = 'RELATIONSHIP' if FIELD_OPTIONS_FIELD_TYPE[entity_field_type.downcase.to_sym] == entity_field['field_options']['field_type'].to_i
    elsif entity_field_type.eql?('DROPDOWN')
      entity_field_type = 'AUTO_COMPLETE'
    end
    fields_count[entity_field_type] = fields_count[entity_field_type].to_i + 1
    return filterable_field_count
  end

  def validate_shared_fields_flag
    return if Account.current.itsm_custom_object_shared_fields?

    return unless @entity_fields.any? do |field|
      source_id = field[:field_options].dig('source_id').to_i
      field_type = field[:field_options].dig('field_type').to_i
      source_id == DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields] && field_type == FIELD_OPTIONS_FIELD_TYPE[:drop_down]
    end

    errors.add(:business_object, code: 'feature_not_enabled', message: I18n.t('admin.business_object.shared_fields_disabled'))
  end
end
