# frozen_string_literal: true

class Sandbox::Decorator::CatalogItemTemplate
  include Sandbox::Formserv::Utils
  include Sandbox::Constants
  include Sandbox::Utils
  include Sandbox::ConflictConstants

  def decorate_data(diff)
    diff[CATALOG_ITEM_SYMBOL].each do |operation, file_data|
      return if operation.eql?(OPERATION_DELETED)
      new_file_data = {}
      file_data.each do |file_name, value|
        if operation.eql?(OPERATION_MODIFIED) || operation.eql?(OPERATION_CONFLICT)
          next if value.values.include?(nil)
          data = decorate_modified_files(value)
          data[:'itil/attachment'] = value[:"itil/attachment"] if Account.current.catalog_item_icon_sb? && value[:"itil/attachment"].present?
          catalog_additional_item_data = generate_additional_items_diff(value[CATALOG_ADDITIONAL_ITEM_SYMBOL], get_id_from_file(file_name.to_s)) if value.key?(CATALOG_ADDITIONAL_ITEM_SYMBOL)
          data.merge!(additional_catalog_items: catalog_additional_item_data) if catalog_additional_item_data.present?
          display_id = value.dig(:sandbox_data,:display_id) || get_catalog_item_display_id(get_id_from_file(file_name.to_s))
        else
          data = value
          display_id = value[:display_id]
        end
        new_file_data[display_id] = data
        file_data.delete(file_name)
      end
      diff[CATALOG_ITEM_SYMBOL][operation] = new_file_data
    end
    diff.delete(CATALOG_ADDITIONAL_ITEM_SYMBOL)
  end

  private

  def modify_field_values(fields)
    dependent_fields = []
    fields.each do |field|
      if field.dig(:field_options,:dependent).to_s.to_bool
        dependent_field = field.delete(:fields)[0]
        internal_fields = filter_all_dependent_fields([],dependent_field)
        dependent_fields.concat(internal_fields)
      end
      if field.dig(:field_options,:isSection)
        fields.concat(field.dig(:fields))
        field.dig(:fields).clear
      end
      # Lookup Field condition
      unless field.dig(:field_options, :conditions).nil?
        # Conditions are stored as JSON string
        field[:field_options][:conditions] = JSON.parse(field.dig(:field_options, :conditions))
      end
    end
    fields.concat(dependent_fields)
  end

  def generate_additional_items_diff(additional_diff, catalog_item_id)
    additional_items_map = {}
    additional_diff.each do |operation, items|
      items.each do |_additional_item_file_name, additional_item_data|
        item_display_id = additional_item_data.delete(:item_display_id)
        if operation.eql?(OPERATION_MODIFIED) || (operation.eql?(OPERATION_CONFLICT) && Account.current.v2_prod?)
          additional_items_map[operation] ||= {}
          additional_items_map[operation][item_display_id] = additional_item_data
        else
          additional_items_map[operation] ||= []
          additional_items_map[operation] << item_display_id
        end
      end
    end
    additional_items_map
  end

  def filter_all_dependent_fields(fields_array,dependent_field)
    fields_array << dependent_field
    return fields_array unless dependent_field[:fields].present?
    internal_field = dependent_field.delete(:fields)[0]
    filter_all_dependent_fields(fields_array,internal_field)
  end


  def get_fields_data(prod_fields, sandbox_fields, ancestor_fields)
    # modify structure for dependent field type.
    modify_field_values(prod_fields)
    modify_field_values(sandbox_fields)
    modify_field_values(ancestor_fields)
    
    # filter field level and choices level columns.
    filter_field_keys(prod_fields, CATALOG_ITEM_SYMBOL)
    filter_field_keys(sandbox_fields, CATALOG_ITEM_SYMBOL)
    filter_field_keys(ancestor_fields, CATALOG_ITEM_SYMBOL)

    # can be removed after 6 months. #temp_code_for_choice_id
    filter_choices_keys(prod_fields, CATALOG_ITEM_SYMBOL)
    filter_choices_keys(sandbox_fields, CATALOG_ITEM_SYMBOL)
    filter_choices_keys(ancestor_fields, CATALOG_ITEM_SYMBOL)

    compare_fields(prod_fields, sandbox_fields, ancestor_fields)
  end

  def diff_key_for_field
    :id
  end

  def field_mapper_key
    CATALOG_ITEM_FIELD_SYMBOL
  end

  def decorate_modified_files value
    decorated_data = {}

    return decorated_data unless FORMSERV_MODULES_BASIC_KEYS.all? { |key| value.key?(key) }

    prod_data = value[:prod_data].deep_symbolize_keys!
    sandbox_data = value[:sandbox_data].deep_symbolize_keys!
    ancestor_data = value[:ancestor_data].deep_symbolize_keys!

    prod_fields = prod_data.delete(:fields)
    sandbox_fields = sandbox_data.delete(:fields)
    ancestor_fields = ancestor_data.delete(:fields)
    api_config_diff = api_config_hash(prod_data.dig(:configs), sandbox_data.dig(:configs))
    decorated_data = generate_diff_hash(prod_data,sandbox_data).deep_symbolize_keys!
    decorated_data.delete(:template_id) if decorated_data.key?(:template_id)
    set_config_hash(api_config_diff, decorated_data) if api_config_diff.present?
    set_config_doc_hash(:doc_field_mapping, decorated_data, prod_data.dig(:configs), sandbox_data.dig(:configs))
    set_config_doc_hash(:signature_list, decorated_data, prod_data.dig(:configs), sandbox_data.dig(:configs))
    set_visibility_hash(decorated_data)

    fields_decorated_data = get_fields_data(prod_fields, sandbox_fields, ancestor_fields)
    decorated_data[:fields] = fields_decorated_data if fields_decorated_data.present?

    decorated_data
  end

  def set_config_doc_hash(config_name, decorated_data, prod_config = {}, sandbox_config = {})
    return if prod_config.blank? && sandbox_config.blank?
    change_hash = generate_diff_hash(prod_config, sandbox_config)
    diff_keys = change_hash.keys.map(&:to_s).select { |x| x.starts_with?(config_name.to_s) }
    return if diff_keys.blank? || decorated_data.blank?
    decorated_data.keys.each do |key|
      next unless key.to_s.starts_with?("configs.#{config_name}")
      decorated_data.delete(key)
    end
    decorated_data[:"configs.#{config_name}"] = []
  end

  def set_config_hash(api_config_diff, decorated_data)
    return if decorated_data.blank?
    api_config_keys = decorated_data.keys.map(&:to_s).select { |x| x.starts_with?("configs.requested_for") }
    return unless api_config_keys.present?
    api_config_keys.map(&:to_sym).each { |k| decorated_data.delete k }
    decorated_data[:'configs.requested_for'] = api_config_diff
  end

  def api_config_hash(prod_config, sandbox_config)
    diff_array = []
    return diff_array if prod_config.blank? && sandbox_config.blank?
    prod_config ||= {}
    sandbox_config ||= {}
    change_hash = generate_diff_hash(prod_config, sandbox_config)
    prod_req_for = prod_config.dig(:requested_for) || {}
    sandbox_req_for = sandbox_config.dig(:requested_for) || {}
    api_config_keys = change_hash.keys.map(&:to_s).select { |x| x.starts_with?("requested_for") }
    diff_array = [ prod_req_for.deep_symbolize_keys!, sandbox_req_for.deep_symbolize_keys!] if api_config_keys.present?
    diff_array
  end

  def set_visibility_hash(decorated_data)
    decorated_data[:agent_group_visibility] = decorate_agent_group(decorated_data[:agent_group_visibility]) if decorated_data.key?(:agent_group_visibility)
    decorated_data[:group_visibility] = decorate_rg(decorated_data[:group_visibility]) if decorated_data.key?(:group_visibility)
  end

  def decorate_agent_group(visibility_array)
    visibility_array.map do |x|
      key = Catalog::ItemConstants.agent_visibility_by_key_options[x]
      I18n.t("catalog.category.item.agent.#{key}")
    end
  end

  def decorate_rg(visibility_array)
    visibility_array.map do |x|
      key = Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY_BY_KEY[x]
      content = "catalog.category.item.requester.#{key}"
      Account.current.msp_enabled? ? I18n.t("#{content}_msp") : I18n.t(content)
    end
  end
end
