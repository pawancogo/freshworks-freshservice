
# frozen_string_literal: true

class Itil::ServiceRequestBusinessRulesController < Itil::BusinessRulesController
  include Admin::BusinessRulesHelper

  private

  def scoper
    sr_br_rules = Workspace.current.ws_business_rules
    sr_br_rules.by_module(:service_request).order_by_position
  end

  def get_label(module_name)
    (module_name == 'current_entity') ? I18n.t('js_translations.business_rules.filter_component.sr_current_entity') : I18n.t("js_translations.business_rules.filter_component.#{module_name}")
  end

  def filter_comp_fields
    fields = current_account.catalog_items.find(params[:item_id]).fs_non_archived_fields
    temp_fields = fields
    temp_fields.each do |field|
      fields.push *field.fields if field.has_section?
    end
    fields
  end
  # Override FilterComponentHelper begin

  def fetch_meta_fields
    META_FIELDS | LOOKUP_FIELDS
  end

  # Override FilterComponentHelper end

  def mobile_scoper
    item_id_filter = params[:item_ids].present? ? { item_id: params[:item_ids].split(',') } : {}
    super.where(item_id_filter)
  end

  def fields_data_for_mobile
    items = current_account.catalog_items.where(id: params[:item_ids].to_s.split(','))

    fields_by_item = items.each_with_object({}) do |item, items_list|
      item_fields = item.fs_visible_fields.each_with_object([]) do |field, output|
        output << field_properties(field)

        if field.has_section?
          field.sec_fields_with_content_fields.each do |sec_field|
            output << field_properties(sec_field)
          end
        end
      end

      items_list[item.id] = {fields: item_fields}
    end

    {fields_by_item: fields_by_item}
  end

  def br_module_type
    :service_request
  end

  def field_properties(field)
    props = Catalog::ItemFormFieldBlueprint.render_as_hash(field, view: :support)
    props.merge!(choices_for_dropdown_field(field))
    props.except(:fields)
  end
end
