# frozen_string_literal: true
class Catalog::ItemFormFieldBlueprint < ApplicationBlueprint
  extend ::Itil::BlueprintHelpers::LookupField
  view :skeleton do
    fields :label, :field_type, :name, :column_name
    field :parent_id
    field :item_id do |field, _options|
      field._parent_form.id
    end
    field :nested_level, name: :level
  end

  # TODO: Check with Frontend and return values only used.
  view :support_base do
    fields :custom, :editable, :required, :link, :id, :form_id
    field :field_options do |field, _options|
      field.field_options_for_api(strip: true, include_expression_details: false)
    end
    field :service_field_type, name: :type
    field :label do |field, options|
      options[:translate] ? field.translated_label : field.label
    end
    field :placeholder do |field, options|
      options[:translate] ? field.translated_placeholder : field.placeholder
    end
    field :choices do |field|
      Catalog::ItemFormFieldChoiceBlueprint.render_as_json(field.choices, view: :base, field: field)
    end
  end

  view :support do
    include_view :support_base
    field :name
    field :field_options do |field, _options|
      # Support create: keep cf_ prefix and add account_id suffix
      field_opts = field.field_options_for_api(strip: false, include_expression_details: true)
      field.add_validation_expr_placeholders(field_opts, strip: false) if field.validation_enabled?
      field_opts
    end
    association :fields, blueprint: Catalog::ItemFormFieldBlueprint, view: :support
  end

  view :support_v2 do
    include_view :support_base
    field :api_name, name: :name
    field :field_options do |field, _options|
      # Support edit: strip cf_ prefix to match api_name format
      field_opts = field.field_options_for_api(strip: true, include_expression_details: true)
      field.add_validation_expr_placeholders(field_opts, strip: true) if field.validation_enabled?
      field_opts
    end
    association :fields, blueprint: Catalog::ItemFormFieldBlueprint, view: :support_v2
  end

  view :service_bot do
    fields :required, :placeholder, :label, :choices
    field :field_options do |field_option|
      { date_only: field_option.date_only? }
    end
    field :name
    field :service_field_type, name: :type
  end

  view :central_skeleton do
    field :nested_root_field_id, name: :root_id
    field :field_options do |field, _options|
      { "date_only" => field.date_only? && (Account.current.sr_date_only_migration_enabled? || field.central_v2_operation.eql?(:create)) } # need to cleanup once date only migration is completed
    end
    field :deleted do |fld, _options|
      fld._parent_form.deleted
    end
    field :get_resource_field_name, name: :resourceFieldName, if: ->(_field_name, field, _options) { field.all_lookup_field? }
    field(:association, if: ->(_field_name, field, _options) { field.all_lookup_field? }) { |field| association_hash(field, 'catalog_requested_item') }
  end

  view :freddy_acl do
    fields :name, :label
  end

  view :export_field_skeleton do
    fields :custom, :editable, :deleted, :required, :visible,
           :placeholder, :label, :type, :column_name , :name, :form_id
    field :field_options do |field, _options|
      field.transform_field_opt_to_api_name
   end
   association :choices, blueprint: Catalog::ItemFormFieldChoiceBlueprint, view: :config_export
  end

  view :config_export do
    include_view :export_field_skeleton
    exclude :form_id
    fields :derived, :reference
    association :fields, blueprint: Catalog::ItemFormFieldBlueprint, view: :config_export
    transform Catalog::ItemFormFieldsTransformer
  end

  view :config_dependencies do
    field :field_options, name: :dependencies do |field, _options|
      field.transform_field_opt_to_api_name(true)
    end
    transform Catalog::ItemFormFieldsTransformerDep
  end
end
