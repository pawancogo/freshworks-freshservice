#frozen_string_literal: true
class Pom::PurchaseOrderFieldBlueprint < ApplicationBlueprint
  view :skeleton do
    fields :label, :field_type, :position
  end

  view :central_skeleton do
    fields :column_name, :required, :default, :name, :deleted, :parent_id
    field :form_id do |field, _options|
      field._parent_form.id
    end
  end

  view :get_update_api do
    field :id
    field :name do |obj|
      obj.name.starts_with?("cf_") ? obj.name[3..-1] : obj.name
    end
    fields :default, :position, :deleted, :required, :label, :placeholder, :type, :choices, :fields, :field_options, :dom_type, :custom
    # field :choices_hash do |obj|
    #   {}.tap { |h| obj.choices.each { |ch| h[ch.id] = ch.value } }
    # end
  end

  view :po_custom_fields do
    field :column_name, name: :column
    field :name do |obj|
      obj.name.starts_with?("cf_") ? obj.name[3..-1] : obj.name
    end
    field :label
    field :dom_type, name: :type
    field :value do |custom_field, options|
      options[:cf_hash][custom_field.name]
    end
    excludes :created_at, :updated_at
  end

  view :config_export do
    field :name do |field|
      field.instance_variable_get(:@name)
    end
    field :label do |field|
      field.instance_variable_get(:@label)
    end
    field :placeholder do |field|
      field.instance_variable_get(:@placeholder)
    end
    fields :type , :default, :deleted, :required, :visible, :editable, :column_type_blob, :internal, :field_options
    association :choices, blueprint: ServiceFormFieldChoiceBlueprint, view: :config_export, name: :choices
  end
end