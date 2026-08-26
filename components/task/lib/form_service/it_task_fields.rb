# frozen_string_literal: true
module FormService::ItTaskFields
  STATUS_CHOICES = [
    { value: 'Open',        id: 1, position: 1, editable: false, custom: false, choice_options: { ola_timer: true, deleted: false} },
    { value: 'In Progress', id: 2, position: 2, editable: false, custom: false, choice_options: { ola_timer: true, deleted: false} },
    { value: 'Completed',   id: 3, position: 3, editable: false, custom: false, choice_options: { ola_timer: false, deleted: false} }
  ].deep_freeze

  DEFAULT_STATUS_CHOICES = [
    { value: 'Open',        id: 1, position: 1, editable: false, custom: false, choice_options: { ola_timer: true, deleted: false} },
    { value: 'In Progress', id: 2, position: 2, editable: false, custom: false, choice_options: { ola_timer: true, deleted: false} },
    { value: 'Completed',   id: 3, position: 3, editable: false, custom: false, choice_options: { ola_timer: false, deleted: false} },
    { value: 'Blocked',     id: 4, position: 4, editable: false, custom: false, choice_options: { ola_timer: false, deleted: false} }
  ].deep_freeze

  NOTIFY_BEFORE_CHOICES = [
    { value: 'Never',       id: 0,    position: 1 },
    { value: '15 Minutes',  id: 900,  position: 2 },
    { value: '30 Minutes',  id: 1800, position: 3 },
    { value: '45 Minutes',  id: 2700, position: 4 },
    { value: '1 Hour',      id: 3600, position: 5 },
    { value: '2 Hours',     id: 7200, position: 6 },
  ].deep_freeze

  DEFAULT_WORKSPACE_FIELD = {
    name: 'workspace_id',
    label: 'Workspace',
    type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
    default: true,
    custom: false,
    deleted: false,
    editable: false,
    field_options: { required_for_create: true, required_for_closure: true }
  }.deep_freeze

  def self.default_field_params
    [
      { label: 'Title', name: 'title', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, field_options: { required_for_create: true, required_for_closure: true } },
      { label: 'Note', name: 'description', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], default: true, field_options: { required_for_create: false, required_for_closure: false } },
      { label: 'Group', name: 'group_id', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, field_options: { required_for_create: false, required_for_closure: false } },
      { label: 'Assign To', name: 'owner_id', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, field_options: { required_for_create: false, required_for_closure: false } },
      { label: 'Status', name: 'status', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, field_options: { required_for_create: false, required_for_closure: false }, choices: status_choices },
      { label: 'Notify Before', name: 'notify_before', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, field_options: { required_for_create: false, required_for_closure: false }, choices: NOTIFY_BEFORE_CHOICES },
      { label: 'Due Date', name: 'due_date', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date], default: true, field_options: { required_for_create: false, required_for_closure: false } },
      { label: 'Planned Start Date', name: 'planned_start_date', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date], default: true, visible: false, field_options: { required_for_create: false, required_for_closure: false } },
      { label: 'Planned End Date', name: 'planned_end_date', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date], default: true, visible: false, field_options: { required_for_create: false, required_for_closure: false } },
      { label: 'Planned Effort', name: 'planned_effort', placeholder: '', type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, visible: false, field_options: { required_for_create: false, required_for_closure: false } }
    ]
  end

  def self.get_default_fields
    field_params = default_field_params
    field_params.insert(2, DEFAULT_WORKSPACE_FIELD.merge({}))
    field_params.each do |field_param|
      field_param.merge!({id: SecureRandom.hex(18)})
    end
  end

  def self.get_default_field_choices(field_name)
    if field_name.eql?('status')
      status_choices
    elsif field_name.eql?('notify_before')
      NOTIFY_BEFORE_CHOICES
    end
  end

  def self.status_choices
    # can be cleaned up after introducing blocked status
    DEFAULT_STATUS_CHOICES
  end
end
