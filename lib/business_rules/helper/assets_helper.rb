# frozen_string_literal: true
module BusinessRules::Helper::AssetsHelper
  def assets_value(field_name, db_fetch = false)
    # API requests can have assets in one of two keys in the request params, "assets" (new format) or "associate_ci" (old format)
    # "assets" key is given preference over "associate_ci" if both are present
    return [] unless cmdb?
    return @current_entity.field_value(field_name) if db_fetch
    return get_ci_list if @params_full.key?('assets')
    ci_associated, item_ids = ci_associated?
    return item_ids if ci_associated
    case @form_type
    when :new_form
      ci_ids_str = @params.dig('cmdb_requests_attributes', 'item_ids')
      ci_ids_str ? ci_ids_str.split(',') : []
    when :edit_form
      @current_entity.field_value(field_name)
    end
  end

  def cmdb?
    Account.current.features_included?(:cmdb)
  end

  def ci_associated?
    [@params_full.key?('associate_ci'), @current_entity.cmdb_requests.map(&:item_id)]
  end

  def get_ci_list
    return [] unless @params_full.dig('assets')
    ci_disp_ids = @params_full.dig('assets').map { |i| i['display_id'] }.tap(&:compact!)
    Account.current.config_items.where(display_id: ci_disp_ids).ids
  end
end
