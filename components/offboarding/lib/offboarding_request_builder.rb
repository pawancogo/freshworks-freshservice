# frozen_string_literal: true
module OffboardingRequestBuilder
  include SupportOnboardingFormservMethods
  include Support::OffboardingRequestBuilderHelper
  def build_offboarding_request
    @offboarding_request = scoper.build
    @offboarding_request.requester = @requester
    @offboarding_request.actor_data_attributes = {
          field_data: construct_field_data,
          actor_id: INITIATOR
    }
    @offboarding_request.request_data = @request_data_fields
  end

  private

  def construct_field_data
    @field_data = []
    @request_data_fields = []
    @field_params = @ofb_params[:ofb_fields]
    actor_fields_array = []
    # form is the source of truth
    @ofb_form.actor_form.active_fields.each do |field|
      field_hash = construct_field_hash(field) # nested fields handled inline
      @field_data << field_hash
      actor_fields_array << field_hash if field_hash[:name].gsub('actor_', '').to_i != 0
    end
    @request_data_fields << populate_actors_info(actor_fields_array)
    @field_data
  end

  def construct_field_hash(field)
    # Allow empty values for fields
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
      custom_date_time_hash(field, field_hash, field_value)
    when :custom_dropdown, :custom_multi_select_dropdown
      custom_dropdown_hash(field_type, field, field_hash, field_value)
    when :custom_lookup_bigint, :custom_multi_lookup
      custom_lookup_bigint_hash(field, field_hash, field_value)
    when :custom_attachment
      field_hash[:value] = []
    else
      field_hash[:value] = field_value
    end
    field_hash
  end

  def scoper
    current_account.offboarding_requests
  end

  def custom_date_time_hash(field, field_hash, field_value)
    if field.field_options["date_only"].to_s == "true"
      field_hash[:options] = "date_only"
      field_hash[:value_date] = field_value
    else
      field_hash[:value_date], field_hash[:value_time] = field_value.split if field_value.present?
      field_hash[:value_date] = field_value if field_value.blank?
    end
  end

  def custom_dropdown_hash(field_type, field, field_hash, field_value)
    selected_choice = []
    multi_select_dropdown = field_type.eql?(:custom_multi_select_dropdown)
    field.choices.each { |choice| selected_choice << choice.id if field_value&.include? choice.value } if multi_select_dropdown
    field_hash[:value] = multi_select_dropdown ? selected_choice : field_value
    if field.dependent?
      dependant_field_hash_construction(field_hash, field)
    elsif field.has_section?
      section_field_hash_construction(field_hash, field, field_value)
    end
  end

  def dependant_field_hash_construction(field_hash, field)
    field_hash[:options] = "dependent"
    field_hash[:options_meta] = []
    field.nested_fields.each do |nf|
      field_hash[:options_meta] << {id: nf.id, name: nf.name, type: nf.type, label: nf.label, value: @field_params[nf.name] || "" }
    end
  end

  def section_field_hash_construction(field_hash, field, field_value)
    field_hash.merge!({options: 'dynamic', options_meta: []})
    field.section_for(field_value).each do |section_field|
      field_hash[:options_meta] << construct_field_hash(section_field)
    end
  end

  def custom_lookup_bigint_hash(field, field_hash, field_value)
    field_value = transform_lookup_values(field.data_source, field_value) if LOOKUP_SOURCE_ATTRIBUTE_MAPPING.key?(data_source_by_key[field.data_source])
    field_hash[:datasource] = field.data_source
    field_hash[:field_options] = field.field_options
    field_hash[:value] = field_value
  end
end
