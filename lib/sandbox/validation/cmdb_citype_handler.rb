class Sandbox::Validation::CmdbCitypeHandler
  include Sandbox::Constants
  include Sandbox::Utils
  include Asset::RefIdHelper
  include Asset::Cache::CiType

  def perform_validation(model_data)
    @validation_message = {}
    validate_creation(model_data[OPERATION_ADDED]) if model_data[OPERATION_ADDED].present?
    validate_modification(model_data[OPERATION_MODIFIED]) if model_data[OPERATION_MODIFIED].present?
  end

  private

  def validate_creation(data)
    cust_ci_types_count = custom_max_ref_id_and_count.count
    data.each do |_filename, changes|
      ci_type = get_ci_type(changes, OPERATION_ADDED)
      ci_type.trigger_create_validations
      cust_ci_types_count += 1 unless ci_type.parent_ci_type || ci_type.is_default
      add_root_availability_error(ci_type) if cust_ci_types_count > 5
      add_to_validation_message(ci_type) if ci_type.errors.any?
    end
  end

  def validate_modification(data)
    data.each do |filename, changes|
      ci_type = get_ci_type(changes, OPERATION_MODIFIED, get_id_from_file(filename.to_s))
      next unless ci_type.disabled_changed?
      if ci_type.disabled?
        association_check_for_disable(ci_type)
      else
        ci_type.errors.add(:enable, I18n.t('itil.ci_type.not_allowed')) if ci_type.parent_disabled?
      end
      add_to_validation_message(ci_type) if ci_type.errors.any?
    end
  end

  def get_ci_type(data, operation, id = nil)
    if operation == OPERATION_ADDED
      ci_type = scoper.new
      ci_type.assign_attributes(data.except(:id))
      ci_type
    else
      ci_type = scoper.find(id)
      data.each { |column, value| ci_type.safe_send(:write_attribute, column, value[1]) }
      ci_type
    end
  end

  def scoper
    Account.current.ci_types
  end

  def association_check_for_disable(ci_type)
    subtree_ids = ci_type.visible_subtree_ids
    association = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('search.config_items')).concat('/', I18n.t('itil.ci_type.products')) if ci_type.asset_prod_asso_present?(subtree_ids)
    association = association ? association.concat('/', I18n.t('itil.ci_type.catalog_items')) : I18n.t('itil.ci_type.catalog_items') if ci_type.catalog_item_asso_present?(subtree_ids)
    ci_type.errors.add(:disable, I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('itil.ci_type.ci_type_association_err'), association: association)) if association
    ci_type.errors.add(:disable, I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('itil.ci_type.last_asset_type_error'))) if ci_type.only_visible_ci_type?
    ci_type.errors.add(:disable, I18n.t('itil.ci_type.not_allowed')) if ci_type.parent_disabled?
  end

  def add_root_availability_error(ci_type)
    ci_type.errors.add(:base, I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('cmdb.ci_type.custom_limit_exceeded')))
  end

  def add_to_validation_message(ci_type)
    @validation_error ||= true
    @validation_message[:cmdb_ci_type] ||= {}
    @validation_message[:cmdb_ci_type][ci_type.label] ||= {}
    ci_type.errors.each { |error_key, error_msg| @validation_message[:cmdb_ci_type][ci_type.label].merge!({ error_key => error_msg }) }
  end
end
