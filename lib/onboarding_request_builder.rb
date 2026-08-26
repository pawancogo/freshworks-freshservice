#frozen_string_literal: true
module OnboardingRequestBuilder
  include SupportOnboardingFormservMethods
  include Support::EmployeeOnboarding::RequestBuilderHelper
  include EmpOnboardingCatalogItemMethods
  def build_onboarding_request
    @onboarding_request = scoper.build
    @onboarding_request.requester = @requester
    @onboarding_request.actor_data_attributes = {
      field_data: construct_field_data,
      item_data: construct_initiator_items,
      actor_id: INITIATOR
    }
    @onboarding_request.request_data = @request_data_fields
  end

  private
  def construct_field_data
    @field_data = []
    @request_data_fields = []
    @field_params = @onb_params[:onb_fields]
    actor_fields_array = []
    #form is the source of truth
    @onboarding_form.actor_form.active_fields.each do |field|
      field_hash = construct_field_hash(field) # nested fields handled inline
      @field_data << field_hash
      actor_fields_array << field_hash if field_hash[:name].gsub('actor_', '').to_i != 0
    end
    @request_data_fields << populate_actors_info(actor_fields_array)
    @field_data
  end

  def construct_field_hash(field) # rubocop:disable Metrics/CyclomaticComplexity,Metrics/PerceivedComplexity,Cop/CopDisableFinder
    #Allow empty values for fields
    field_name = field.name
    field_value = @field_params[field_name]
    field_type = ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[field.type]
    field_hash = {
      id: field.id,
      name: field_name,
      type: field.type,
      label: field.label
    }
    case field_type
    when :custom_date_time
      if field.field_options["date_only"].to_s == "true"
        field_hash[:options] = "date_only" 
        field_hash[:value_date] = field_value
      else
        field_hash[:value_date],field_hash[:value_time] = field_value.split if field_value.present?
        field_hash[:value_date] = field_value if field_value.blank?
      end
    when :custom_dropdown, :custom_multi_select_dropdown
      selected_choice = []
      multi_select_dropdown = field_type.eql?(:custom_multi_select_dropdown)
      field.choices.each { |choice| selected_choice << choice.id if field_value&.include? choice.value } if multi_select_dropdown
      field_hash[:value] = multi_select_dropdown ? selected_choice : field_value
      if field.dependent?
        field_hash[:options] = "dependent"
        field_hash[:options_meta] = []
        field.nested_fields.each do |nf|
          field_hash[:options_meta] << {id: nf.id, name: nf.name, type: nf.type, label: nf.label, value: @field_params[nf.name] || "" }
        end
      elsif field.has_section?
        field_hash.merge!({options: 'dynamic', options_meta: []})
        field.section_for(field_value).each do |section_field|
          field_hash[:options_meta] << construct_field_hash(section_field)
        end
      end
    when :custom_lookup_bigint, :custom_multi_lookup
      if LOOKUP_SOURCE_ATTRIBUTE_MAPPING.keys.include?(data_source_by_key[field.data_source])
        field_value = transform_lookup_values(field.data_source, field_value)
      end
      field_hash[:datasource] = field.data_source
      field_hash[:field_options] = field.field_options
      field_hash[:value] = field_value
    when :custom_attachment
      field_hash[:value] = field_value.presence || []
    else
      field_hash[:value] = field_value
    end
    field_hash
  end

  def construct_initiator_items
    @actor_id = INITIATOR
    items_data = items_from_kits(construct_form_data(@field_data))
    item_ids = items_data.values_at(:m_item_ids).flatten
    prefill_item_hash = transform_prefill_data(items_data[:prefill_item_hash]) || {}

    return {} if item_ids.empty?
    item_ids = catalog_item_scoper.visible_to_user(@requester).where(id: item_ids).ids
    items_with_mandatory_fields = catalog_item_scoper.where(id: item_ids).select { |item| !item.required_fields.empty? }

    items_with_no_prefill_data = filtered_items(items_with_mandatory_fields, prefill_item_hash)
    item_data = (item_ids - items_with_no_prefill_data).product([[]]).to_h
    # Merge prefill_item entries that are not in items_with_no_prefill_data into item_data
    item_data.merge!(prefill_item_hash.select { |item_id, _| item_data.key?(item_id) })
  end

  def transform_prefill_data(prefill_item_hash)
    return if prefill_item_hash.empty?
    prefill_item_hash.each do |_item_id, prefill_data|
      prefill_data.each do |data|
        data["options_meta"] = data.delete("nested_rules") if data["nested_rules"]
      end
    end
  end

  def filtered_items(items_with_mandatory_fields, prefill_item_hash)
    # This method selects items that have mandatory fields but no corresponding prefill data.
    filtered_items = items_with_mandatory_fields.select do |item|
      item.required_fields.any? do |field|
        !field_has_prefill_data?(item, field, prefill_item_hash) ||
          (field.field_options['section_info'] && validate_dynamic_section_fields(item, field, prefill_item_hash))
      end
    end
    filtered_items.map(&:id)
  end

  def field_has_prefill_data?(item, field, prefill_item_hash)
    prefill_item_hash[item.id]&.any? { |prefill| prefill["name"] == field.name }
  end

  def validate_dynamic_section_fields(item, field, prefill_item_hash)
    selected_choice = fetch_prefill_value(item, field, prefill_item_hash)
    section_info = JSON.parse(field.field_options['section_info'])
    selected_choice_id = get_section_field_id(section_info, selected_choice)
    # Return true if there is no valid selected choice ID or if any required nested field lacks prefill data
    return true unless selected_choice_id
    # Return true if any required nested field lacks prefill data
    field.fields.any? do |nested_field|
      selected_choice_id.include?(nested_field.id) && nested_field.required && !field_has_prefill_data?(item, nested_field, prefill_item_hash)
    end
  end
  def fetch_prefill_value(item, field, prefill_item_hash)
    prefill_item_hash[item.id].find { |prefill| prefill["name"] == field.name }&.dig("value")
  end

  def get_section_field_id(section_info, selected_choice)
    section_info.each do |section|
      return section['sectionFields'] if section['sectionChoices'].include?(selected_choice)
    end
    nil
  end

  def catalog_item_scoper
    current_account.catalog_items.active.visible
  end

  def scoper
    current_account.employee_onboardings
  end
end
