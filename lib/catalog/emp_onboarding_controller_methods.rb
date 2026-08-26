# frozen_string_literal: true
module Catalog::EmpOnboardingControllerMethods
    include Cmdb::LocationsHelper

    EOB_EXCLUDED_FIELD_TYPES = %w(custom_static_rich_text custom_url custom_date).freeze

    # getting category model name
    def category_eval_scoper
        current_account.catalog_categories.visible
    end

    def load_categories
      return if params[:search_term].present? # Disable category selection since search is global
      if params[:category_id] # fetch items of one category
        @category = category_eval_scoper.find(params[:category_id])
      else # initial call. load all categories
        @categories = category_eval_scoper.select("id, name")
        @category = @categories.first
      end
    end
    
    def load_items
      category_selection = params[:search_term] ? nil :  @category
      args = {only_published: true, item_type: Catalog::ItemConstants::ITEM_TYPE[:permanent]}
      @items = Catalog::Item.search_item(current_account, category_selection, params[:search_term], args, params[:page])
      @item_details = items_hash(@items)
    end

    private

    def get_ci_custom_fields_data(catalog_item)
      ci_fields_data = []
      set = Set.new
      ci_custom_fields = catalog_item.fetch_fields
      return ci_fields_data if ci_custom_fields.blank?
      ci_custom_fields.each do |field|
        lookup_field = field.lookup_field? || field.multi_lookup_field?
        next if EOB_EXCLUDED_FIELD_TYPES.include?(field.field_type) || (lookup_field && LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source.to_i] != :locations) || field.skip_field_type?
        ci_field_hash = {}
        dynamic_field_array = []
        level_dependent = field.field_options[:dependent]
        if !field.fields.blank? && !level_dependent
          field.fields.each do |dynamic_fields|
            next if dynamic_fields.skip_field_type?
            dynamic_field_array << dynamic_fields.name
            set << dynamic_fields.name
            ci_custom_fields << dynamic_fields
          end
        end
        ci_field_hash[:choices] = get_ci_custom_field_choices(field)
        ci_field_hash[:data_source] = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source.to_i]  if lookup_field
        ci_field_hash[:nested_fields] = field.nested_level_json if field.field_type == 'nested_field'
        ci_field_hash.merge!({
                      name: field.name,
                      label: I18n.t('support.employee_onboarding.prefill_as', field_name: RailsFullSanitizer.sanitize(field.label)),
                      field_type: field.multi_select_field? ? 'no_operator_multiselect' : 'no_operator',
                      field_dom_type: field.field_type })
        ci_field_hash[:dynamic_fields_mapping] = dynamic_field_array
        ci_field_hash[:is_dynamic_field] = set.include?(field.name)
        ci_fields_data << ci_field_hash
        end
      ci_fields_data
    end

    def get_ci_custom_field_choices(field)
      case field.field_type
      when 'custom_dropdown'
        field.picklist_values.map { |c| [c.value, c.value ] }.to_h
      when 'custom_multi_select_dropdown'
        field.picklist_values.map { |c| [c.id, c.value ] }.to_h
      when 'custom_checkbox'
        { 'selected': I18n.t('custom_reports.checkbox.selected'), 'not_selected': I18n.t('custom_reports.checkbox.not_selected') }
      when 'custom_lookup_bigint', 'custom_multi_lookup'
        location_tree(Account.current.cmdb_locations.select('id, name, ancestry').arrange(order: :name)) if LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source.to_i] == :locations
      when 'nested_field'
        field.nested_choices_with_special_case([[''.freeze, t('none')]])
      when 'custom_text'
        { choices: [ {choices: [], label: I18n.t('js_translations.filter_component.placeholders.enter_text'), name: 'enter_input', type: 'TEXT' } ] }
      when 'custom_paragraph'
        { choices: [ {choices: [], label: I18n.t('js_translations.filter_component.placeholders.enter_text'), name: 'enter_input', type: 'PARAGRAPH' } ] }
      else
        []
      end
    end
end
