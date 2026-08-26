module Ticket::TicketCustomFields
  include Itil::MultiselectMethods
  include Itil::LookupMethods
  include Itil::NonFilterableFieldMethods

  def custom_fields
    @custom_fields = FlexifieldDef.includes(:flexifield_def_entries).where(name: "Ticket_#{account_id}") 
  end

  def custom_field_attribute attribute, args

    attribute = attribute.to_s
    return custom_field[attribute] unless attribute.include?("=")

    field = attribute.to_s.chomp("=")
    args = args.first if !args.blank? && args.is_a?(Array)
    self.ff_def = flexi_fields_def_id
    set_ff_value field, args
  end

  def all_custom_fields_values(fetch_type = nil)
    if fetch_type == :id
      values = custom_field_with_id
    elsif fetch_type == :value
      values = custom_field_values
    elsif fetch_type == :value_as_str
      values = custom_field_values_str
    elsif fetch_type == :mobile
      values = custom_field_values_mobile
    else
      values = custom_field
    end
    values
  end

  def active_custom_fields_values(fetch_type = nil)
    custom_fields = all_custom_fields_values(fetch_type)
    custom_fields.except!(*workspace.memoized_archived_ticket_fields.keys)
  end

  def non_flexifield_values(fetch_type = nil)
    values = multi_select_data(fetch_type)
    values.merge!(lookup_field_data(fetch_type))
    values.merge!(global_field_values(false))
    values
  end
  alias_method :all_lookup_field_values, :non_flexifield_values

  def custom_field_value(field_name, fetch_type = nil)
    all_custom_fields_values(fetch_type)[field_name.to_s]
  end

  def global_field_values(exclude_archived = true)
    gf_values = workspace.all_ticket_custom_fields(exclude_archived: exclude_archived).each_with_object({}) do |field, hsh|
      next unless field.global_field? && TicketConstants::GLOBAL_FIELD_TYPES.include?(field.field_type)
      hsh[field.name] = ticket_additional_data&.safe_send(field.prefered_ff_col)
    end
    gf_values.merge!(retrieve_text_and_para_field_values(exclude_archived: true, global_context: true))
    gf_values
  end

  private

  def flexi_fields_def_id
    @flexi_fields_def_id ||= FlexifieldDef.find_by(name: "Ticket_#{account_id}").id
  end

  def custom_field_aliases
    if flexifield
      flexifield.flexifield_def.workspace = workspace
      ff_aliases
    else
      ff_def = account.ticket_field_def
      ff_def.workspace = workspace
      ff_def.ff_aliases
    end
  end

  def custom_field_values
    @custom_field_with_values ||= fetch_custom_field_values(:value)
  end

  def custom_field_with_id
    @custom_field_with_id ||= fetch_custom_field_values(:id)
  end

  def custom_field_values_str
    @custom_field_with_values_str ||= fetch_custom_field_values(:value_as_str)
  end

  def custom_field_values_mobile
    @custom_field_values_mobile ||= fetch_custom_field_values(:mobile)
  end

  def fetch_custom_field_values(fetch_type = nil)
    values = retrieve_ff_values
    values.merge!(non_flexifield_values(fetch_type))
  end
end
