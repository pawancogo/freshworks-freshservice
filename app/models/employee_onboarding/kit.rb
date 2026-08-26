# frozen_string_literal: true
class EmployeeOnboarding::Kit < OnboardingData
  include EmpOnboardingCatalogItemMethods
  include LookupFields::Constants
  include LookupFields::BoLookupHelper

  before_save :set_requestable_id
  after_commit :clear_kits_index_from_cache

  scope :initiator_kits, -> { where(actor_id: INITIATOR) }

  [:name].each do |attribute|# need to  add validation when set explicitly(setters need to be added for console)
    define_method "#{attribute}" do
      field_data[attribute.to_s]
    end
  end

  def conditions
   field_conditions = field_data['conditions']
   fid_dsource_hash = construct_fid_dsource_mapping
   fids = fid_dsource_hash.keys
   field_conditions['data'].each do|condition|
    condition['value_mapping'] = construct_value_mapping(fid_dsource_hash, condition)  if fids.include?(condition['field'])
   end
   field_conditions
  end

  def items
    populate_item_details(item_data)
  end

  # Overrides onboarding_data getter. Since this is array of hashes
  def field_data=(field_values)
    data = construct_field_data(field_values)
    write_attribute(:field_data, data)
  end

  def item_data=(item_values)
    item_values.each do |elem|
      elem = elem.to_unsafe_h if elem.respond_to?(:to_unsafe_h)
      elem = elem.with_indifferent_access
      elem[:id] = elem[:id].to_i
    end
    write_attribute(:item_data, item_values)
  end
  def item_data
    read_attribute(:item_data) || []
  end

  def condition_array
    field_data['conditions']['data']
  end

  def va_conditions
    @conditions ||= conditions['data'].collect do |condition|
      condition.symbolize_keys!
      condition[:name] = 'onboarding_kit'
      condition[:getter] = condition.delete(:field)

      # default - "RuleEngine::Handlers::Rules::Text"  RuleEngine::VaConfig::VA_HANDLERS[:rule][:default]
      RuleEngine::Condition.new(condition)
    end
  end

  def matches(form_data, actions = nil)
    # form_data = {"field_id": "Emp1", ...}
    return true if va_conditions.empty?
    to_ret = false
    va_conditions.each do |con|
      begin
        form_field_hash = con&.handler&.rule_hash[:getter]
        operator = con&.handler&.rule_hash[:operator]
        value = form_data[form_field_hash] if form_field_hash.present?
        to_ret = if value.is_a?(Array)
                   (operator.eql?('does_not_include') ? (value.all? { |val| con.matches({ "#{form_field_hash}" => val }, actions) }) : (value.any? { |val| con.matches({ "#{form_field_hash}" => val }, actions) }))
                 else
                   con.matches(form_data, actions)
                 end
        return false if !to_ret
      rescue => e
        NewRelic::Agent.notice_error(e, {account_id: account_id})
        return false
      end
    end
    to_ret
  end

  private

  def get_initiator_lookup_fields
    Account.current.employee_onboarding_form.reload.actor_form.lookup_fields.as_json
  end

  def construct_fid_dsource_mapping
    get_initiator_lookup_fields.each_with_object({}) { |field, result_hash| result_hash[field['id']] = field['field_options']['data_source'] }
  end

  def get_datasource_value(data_source, values) # need to remove here when the lookup_fields provide support
    query = { id: values }.tap { |q| q[:deleted] = false if ACCOUNT_ASSOCIATIONS_BY_KEY[data_source].eql?(:config_items) }
    Account.current.send(ACCOUNT_ASSOCIATIONS_BY_KEY[data_source]).where(query).select(DATA_SOURCES_SELECT[ACCOUNT_ASSOCIATIONS_BY_KEY[data_source]]).group_by(&:id)
  end

  def construct_value_mapping(fid_dsoucre_hash, condition)
    data_source = fid_dsoucre_hash[condition['field']]
    return bo_value_mapping(data_source, condition) if data_source.starts_with?('bo_')
    value_mapping = get_datasource_value(data_source.to_i, condition['value'])
    condition['value'].map(&:to_i).each_with_object({}) { |source_id, result_hash| result_hash[source_id] = value_mapping[source_id]&.first&.name || SOURCE_VALUE_DELETED }
  end

  def bo_value_mapping(data_source, condition)
    condition_ids = condition['value']&.map(&:to_i) || []
    bo_id = data_source.split('_').last.to_i

    records_data = bo_value(bo_id, condition_ids) || []
    value_mapping = records_data.each_with_object({}) { |data, mapping| mapping[data[:id]] = data[:value] }
    condition_ids.each_with_object({}) { |source_id, result_hash| result_hash[source_id] = value_mapping[source_id].to_s }
  end

  def construct_field_data(field_values)
    {name: RailsFullSanitizer.sanitize(field_values[:name]), conditions: {data: field_values[:conditions][:data] || [] } }
  end

  def populate_item_details(item_data)
    return [] if item_data.blank?
    mandatory_info = item_data.each_with_object({}) { |item, result| result[item['id'].to_i] = item['required'] }
    prefill_data = item_data.each_with_object({}) { |item, result| result[item['id'].to_i] = item['prefillData'] }
    items_list = get_items(mandatory_info.keys)
    items_info(items_list).each do |item|
      item[:required] = mandatory_info[item[:id]] || false
      item[:prefillData] = prefill_data[item[:id]] || []
    end
  end

  def clear_kits_index_from_cache
    account.clear_kits_index_from_cache
  end

  def set_requestable_id
    self.requestable_id = 0
  end
end
