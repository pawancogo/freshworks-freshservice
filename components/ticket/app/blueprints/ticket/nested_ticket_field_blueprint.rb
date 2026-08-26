class Ticket::NestedTicketFieldBlueprint < ApplicationBlueprint

  view :skeleton do
    fields :name, :label, :description, :field_type, :level, :deleted, :workspace_id
    field :column_name do |obj|
      obj.field_column_name
    end
    field :_module do |obj|
      Helpdesk::TicketField.name
    end
  end

  view :central_heavy_fields do
    field :picklist_values_by_display_id, name: :choices
    fields :deleted, :label_in_portal, :updated_at, :label, :description
  end

  view :public_api_index do
    field :name do |obj|
      obj.field_display_name
    end
  	fields :id, :label, :label_in_portal, :level, :description, :created_at, :updated_at
  	field :ticket_field_id, name: :field_id
  end

  # this view is used by api_ticket_fields_controller
  view :public_api_ticket_fields do
    include_view :public_api_index
    excludes :field_id
    field :ticket_field_id
  end

  view :private_api_index do
    include_view :public_api_index
    field :label, extractor: CustomLocaleExtractor, i18n_path: 'ticket_fields.fields'
    # temp hack to support legacy behavior on export
    # ideally, we should get only field details from the FE and render the labels in the worker itself
    field :label, name: :export_label, extractor: LocaleExtractor, i18n_path: 'ticket_fields.form_fields'
  end

  view :channel_fd_api do
    include_view :private_api_index
    field :column_name do |obj|
      obj.flexifield_def_entry&.flexifield_name
    end
  end

  view :channel_internal do
    include_view :private_api_index
    field :name, name: :field_name # name field with account_id suffix
  end

  view :support do
    fields :id, :name, :field_name, :description, :flexifield_def_entry_id, :level, :deleted
    field :parent_name do |f|
      f.ticket_field.name
    end
    field :translated_label_in_portal, name: :label
  end

  view :service_bot do
    fields :id, :level
    field :field_display_name, name: :name
    field(:label) { |field| User.current.agent? ? field.label : field.label_in_portal }
  end

  view :config_export do
    fields :label_in_portal, :description, :level, :label, :api_name, :state
    field(:name) { |tf| tf.export_name }
  end
end
