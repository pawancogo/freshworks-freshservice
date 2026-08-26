# frozen_string_literal: true
class Helpdesk::FieldChoice
  include Workspace::ChoiceHelper
  VALID_ATTRIBUTES = %w(id pickable_id value display_id position pickable_type shareable_id shareable_type api_name).freeze
  TF_MODEL = 'Helpdesk::TicketField'
  HELPDESK_PL_MODEL = 'Helpdesk::PicklistValue'
  ITIL_SHARED_PL_MODEL = 'Itil::SharedPicklistValue'

  attr_accessor(*VALID_ATTRIBUTES)

  def initialize(args = {})
    args.extract!(VALID_ATTRIBUTES)
    VALID_ATTRIBUTES.each { |var| instance_variable_set("@#{var}", args[var]) if args.key?(var) }
  end

  def sub_picklist_values
    instance_variable_defined?('@pickable_type') ? Account.current.ticket_picklist_data_from_cache.fetch(cached_picklist_key, []) : Account.current.category_picklists_from_cache.fetch(cached_picklist_key, [])
  end
  alias :item_picklist_values :sub_picklist_values

  def pickable
    case pickable_type
    when TF_MODEL
      ticket_field
    when HELPDESK_PL_MODEL
      picklists_by_pickable.fetch(cached_picklist_key(id_type: 'pickable_id', model_type: TF_MODEL), nil) || picklists_by_pickable.fetch(cached_picklist_key(id_type: 'pickable_id', model_type: HELPDESK_PL_MODEL), nil)
    end
  end

  def custom_translatable?
    @shareable_type.present? || !!pickable&.custom_translatable?
  end

  def translated_value
    CustomTranslate.label(value)
  end

  def default?
    !!ticket_field&.default?
  end

  def choices
    sub_picklist_values.collect { |c| [c.value, c.value] }
  end

  def admin_pg_array
    [value, value, id, choice_ws_enabled]
  end

  private

  def picklist_model_type(model_type)
    model_type.presence || (instance_variable_defined?('@pickable_type') ? HELPDESK_PL_MODEL : ITIL_SHARED_PL_MODEL)
  end

  def picklists_by_pickable
    Account.current.ticket_picklists_cached_by_pickable
  end

  def cached_picklist_key(id_type: 'id', model_type: nil)
    "#{instance_variable_get("@#{id_type}")}_#{picklist_model_type(model_type)}"
  end

  def ticket_field
    Account.current.ticket_fields_from_cache_by_id[pickable_id]
  end
end
