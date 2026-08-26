class Itil::CustomFormFieldBlueprint < ApplicationBlueprint
  extend ::Itil::BlueprintHelpers::LookupField
  view :skeleton do
    field :central_v2_name, name: :name
    fields :label, :description, :active, :field_type, :position, :required,
           :required_for_closure, :level, :column_name, :deleted
    field :picklist_values_by_display_id, name: :choices
    field :is_default_field?, name: :default
    field :central_field_options, name: :field_options
    field :workspace_id
    field :get_resource_field_name, name: :resourceFieldName, if: ->(_field_name, field, _options) { field.all_lookup_field? }
    field(:association, if: ->(_field_name, field, _options) { field.all_lookup_field? }) { |field| association_hash(field, 'itil_change') }
  end

  view :central_associations do
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :workspace_association, if: -> (obj, _item) { obj.workspace_id.present? }
  end

  view :central_heavy_fields do
    fields :label, :description, :active, :position, :required, :deleted, :level, :required_for_closure, :workspace_id, :updated_at
    field :picklist_values_by_display_id, name: :choices
  end

  view :config_export do
    fields :label, :description, :active, :type, :field_type, :position, :required, :required_for_closure, :deleted, :api_name
    field(:field_options) { |field| field.parsed_field_options }
    transform Itil::CustomFormFieldTransformer
    field(:workspace_api_name) { |field| field.workspace.api_name }
    field(:name) { |field| field.export_name }
    association :nested_fields, blueprint: Itil::NestedFieldBlueprint, view: :config_export, name: :levels, if: ->(_field_name, field, _options) { Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) }
    association :ws_field_mappings, blueprint: Itil::CustomFieldWsMappingBlueprint, view: :config_export, unless: ->(field, _options) { field.workspace_field? } do |field|
      field.ws_field_mappings.select { |mapping| mapping.workspace.present? && !mapping.workspace.archived? }
    end
    association :picklist_values, blueprint: Itil::PicklistValueBlueprint, view: :config_export, name: :picklist_values_attributes, if: ->(field, _options) { Helpdesk::TicketField::ALL_PICKABLE_TYPES.include?(field.field_type) }
    field :itil_statuses, name: :itil_statuses_attributes, if: -> (field, _options) { field.status_field? } do |field|
      Itil::StatusBlueprint.render_as_hash(field.itil_statuses.visible, view: :config_export)
    end
    field :shared_category_choices, if: -> (field, _options) { field.field_type == Helpdesk::TicketField::DEFAULT_CATEGORY } do
      Itil::SharedPicklistValueBlueprint.render_as_hash(Account.current.category_picklist_values, view: :config_export)
    end
  end

  view :config_dependencies do
    field :dependencies, if: ->(object, _options) { object.bo_lookup? || object.parsed_field_options[:conditions].present? } do |field, _options|
      Itil::CustomFormFieldTransformer.new.transform_dependency(field.attributes.with_indifferent_access, field)
    end

    transform InstanceManagement::DependencyTransformer
  end
end
