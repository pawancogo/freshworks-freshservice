# frozen_string_literal: true

class EmployeeOnboardingForm < ServiceForm
  include FormService::EmpOnboardingConstants
  include ::Formserv::EobFormFieldCentralMethods
  include ::UtilityConcerns::CentralService

  after_commit :store_form_data, on: :create

  belongs_to :account

  acts_as_form field_class: 'EmployeeOnboardingFormField',
               form_id: 'service_form_id',
               legacy_field_types_support: true

  include LookupFields::LegacyConstants

  def clear_eob_groups
    account.clear_onboarding_groups_from_cache
  end

  def clear_actors_cache
    account.clear_onboarding_actors_from_cache
  end

  # EOB GA - actors key would've been added in the below two methods
  def actors
    (actors_hash = form_data[:actors]) ? actors_hash.each_with_object({}) { |elem, res| res[elem[:id]] = elem[:name] } : TRANSLATED_ACTORS_BY_KEY
  end

  def active_actor_ids
    (actors_hash = form_data[:actors]) ? actors_hash.collect { |actor| actor[:id] if actor[:active] }.compact : ACTORS_BY_KEY.keys
  end

  def actor_info (actor_id = INITIATOR)
    actors_from_cache(!actor_id.eql?(INITIATOR)).find { |actor|  actor[:id] == actor_id }
  end

  def actors_from_cache (email_template = false)
    actors = actors_with_reliable_fields
    if email_template
      actors.each do |actor|
        unless actor[:id] == INITIATOR
          email_notification = account.email_notifications.find_by(notification_type: actor[:email_type])
          actor_email = email_notification.get_requester_template
          actor[:email] = {subject: actor_email[0], message: actor_email[1], options: email_notification.options}
        end
      end
    end
    actors
  end

  def actors_with_reliable_fields
    visible_fields = form_data[:fields].keys.select { |f| f.split('.').first.to_i.eql?(INITIATOR) }.collect { |f| f.split('.').last }
    actors_array = account.onboarding_actors_from_cache
    actors_array.each do |actor|
      next if actor[:id].eql?(INITIATOR)
      actor[:visible_initiator_fields] = visible_fields & actor[:visible_initiator_fields]
    end
    actors_array
  end

  def validate_visible_fields(input_fields)
    db_initiator_fields = form_data[:fields].keys.select { |f| f.split('.').first.to_i.eql?(INITIATOR) }.collect { |f| f.split('.').last }
    (input_fields - db_initiator_fields).any?
  end

  def actor_form(actor_id = INITIATOR) # here only section fields can be queried
   fields.detect { |field| ["#{PREV_ACTORS[actor_id]}_form", "actor_#{actor_id.to_i}"].include?(field.name) }
  end

  def actor_items(actor_id)
    form_items[actor_id] || []
  end

  def email_const(actor_id)
   active_users.find { |actor| actor[:id] == actor_id }.try(:[], :email_type)
  end

  def available_email_const
    notification = EMAIL_CONSTANTS.dup
    active_users.each { |actor| notification.delete(actor[:email_type]) if actor[:email_type] }
    notification.first unless notification.empty?
  end

  def email_template(actor_id)
    condition = { notification_type: email_const(actor_id.to_i), workspace_id: Workspace.primary_workspace_display_id }
    account.email_notifications.where(condition).first unless actor_id.to_i.eql?(INITIATOR)
  end

  def form_items
    return {} unless account.service_catalog_enabled?
    @form_data ||= (form_data && form_data[:items]) ? form_data[:items] : {}
  end

  def mandatory_items_map(actor_id)
    actor_items(actor_id).each_with_object({}) { |a_item, a_items| a_items[a_item['id']] = a_item['required'] }
  end

  def fetch_items(user = nil, actor_id = INITIATOR)
    items_list = mandatory_items_map(actor_id)
    return [] if items_list.blank?

    allowed_items = 'account.catalog_items.active.visible.where(id: items_list.keys)'
    allowed_items += (".visible_to_user(user,'catalog_items.id,catalog_items.name,catalog_items.display_id')") if user
    eval(allowed_items).each_with_object([]) do |item_obj, c_items|
      item_id = item_obj.id
      c_items << { id: item_id, name: item_obj.name, required: items_list[item_id], display_id: item_obj.display_id }
    end
  end

  [:department, :reporting_manager].each do |elem|
    define_method("#{elem}_field") do
      form_data.dig(:approvals, :fields, elem)
    end
  end

  def auto_approve?(field) # field is reporting manager or dept
    form_data.dig(:approvals, :auto_approve, field)
  end

  def active_users
    (actors = form_data[:actors]) ? actors.select { |actor| actor[:active] == true } : []
  end

  def sync_to_db(actor_id: INITIATOR) # this method will delete the actor_fields and update when the form is present
    form_data[:fields].delete_if { |f| f[0].split(".").first.to_i == actor_id }
    form = actor_form(actor_id)
    return if form.nil?
    fields = form.active_fields_with_section
    form_data[:fields].merge!(fields.each_with_object({}) { |field, h| h["#{actor_id}.#{field.id}"] = field.onboarding_form_meta })
    form_data_will_change!
  end

  def after_commit_callbacks(actor_id = nil, sync_initiator = true)
    sync_to_db(actor_id: actor_id) if actor_id && actor_id != INITIATOR
    sync_to_db if sync_initiator
    save!
    clear_actors_cache
    version_update
  end

  def version_update
    fields
  end

  def fetch_placeholders(actor_id = INITIATOR)
    form = actor_form(actor_id)
    fields = form.active_fields_with_section
    af = fields.map(&:as_json)
    cus_fields = []
    af.each do |field|
      if FormService::EmpOnboardingConstants::WHITELISTED_PLACEHOLDER_FIELD_TYPES.include?(field['type'])
        tmp_hash = {}
        tmp_hash['field'] = (field['name'] == "doj") ? "date_of_joining" : field['name']
        tmp_hash['label'] = field['label']
        tmp_hash['date_time_field'] = field['type'] == ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time] && !field.dig('field_options', 'date_only') # sending date_time_field to handle placeholders in workflow.
        tmp_hash['type'] = field['type'] # sending field type to handle placeholders in workflow.
        tmp_hash['data_source'] = field.dig('field_options', 'data_source') # sending data source to handle placeholders in workflow.
        cus_fields << tmp_hash
      end
    end
    cus_fields
  end

  private

  def store_form_data
    # Should we update only the required form here
    form_meta = { fields: {}, groups: [] }
    self.form_data = form_meta
    update_columns(form_data: form_meta)
  end
end
