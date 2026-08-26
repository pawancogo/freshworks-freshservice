module Support::EmployeeOnboarding::RequestBuilderHelper
  include FormService::EmpOnboardingConstants
  def populate_actors_info(field_values)
    result_hash = Hash['actors': {"#{INITIATOR.to_s}": {value: @requester&.id || current_user.id , internal: true}}]
    active_actor_ids = active_actors.collect { |actor| actor[:id] }.compact
    (active_actor_ids - [INITIATOR]).each do |actor_id|
      if check_internal_actor?(actor_id)
        result_hash[:actors][actor_id] = {value: find_actor_field_value(actor_id, field_values).to_i, internal: true}
      else
        result_hash[:actors][actor_id] = {value: find_actor_field_value(actor_id, field_values), internal: false}
      end
    end
    result_hash
  end

  private

  def onboarding_form
    @oeb_form ||= current_account.employee_onboarding_form
  end

  def active_actors
    @active_actors ||= onboarding_form.active_users
  end

  def check_internal_actor?(actor_id)
    active_actors.any? { |actor| actor[:id].eql?(actor_id) and actor[:internal] }
  end

  def transform_lookup_values(data_source, field_value)
    if field_value.is_a?(Array)
      query = ["#{LOOKUP_SOURCE_ATTRIBUTE_MAPPING[data_source_by_key[data_source]]} IN (?)", field_value]
      current_account.send(LookupFields::Constants::ACCOUNT_ASSOCIATIONS_BY_KEY[data_source]).where(sanitize(query)).map(&:id)
    else
      query = ["#{LOOKUP_SOURCE_ATTRIBUTE_MAPPING[data_source_by_key[data_source]]} = ?", field_value]
      current_account.send(LookupFields::Constants::ACCOUNT_ASSOCIATIONS_BY_KEY[data_source]).find_by(sanitize(query))&.id
    end
  end

  def sanitize(array)
    ActiveRecord::Base.send(:sanitize_sql_array, array)
  end

  def data_source_by_key
    LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY
  end

  def find_actor_field_value(actor_id, field_values) # here were the iteration for the fields
    return nil if actor_id.eql?(INITIATOR)
    field_values.each do |field|
      field.deep_symbolize_keys!
      return  field[:value] if field[:name].gsub('actor_', '').to_i == actor_id
    end
  end
end
