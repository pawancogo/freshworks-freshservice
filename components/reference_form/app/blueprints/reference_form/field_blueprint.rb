# frozen_string_literal: true
module ReferenceForm
  class FieldBlueprint < ApplicationBlueprint
    extend Catalog::ItemApiMethods

    view :central_skeleton do
      fields :label, :required, :placeholder, :deleted, :type, :field_type, :name, :field_options, :workspace_id
      field :module_id do |field|
        field._parent_form.module_id
      end
    end

    view :api_show do
      fields :id, :position, :required, :deleted, :placeholder, :field_type, :name, :workspace_id, :account_id, :created_at, :updated_at
      field :field_options do |field, options|
        field.revert_regex_validation_constraint_to_original if options[:revert_regex_validation_for_display]
        opts = field.field_options.dup
        strip_validation_keys_from_field_options!(opts) if options[:strip_validation_keys_from_public_api] && field.validation_enabled?
        opts
      end
      field :archived?, name: :archived
      field :label do |field|
        field.content_field? ? CGI.unescapeHTML(field.label) : field.label
      end
      field :service_form_id, if: -> (_obj, options) { options[:form].present? } do |_obj, options|
        options[:form].service_form_id
      end
      field :choices do |form_field, _opts|
        # Only include choices if id is present
        ReferenceForm::ChoiceBlueprint.render_as_json(form_field.active_choices, view: :field_choices)
      end
      association :fields, blueprint: ReferenceForm::FieldBlueprint, view: :api_show
    end

    view :api_index do
      fields :id, :label, :type, :field_type, :translated_field_type
      field :field_options do |field|
        { archived: field.archived?, update_in_progress: field.update_in_progress? }
      end
      field :archived?, name: :archived
      field :form_id, if: -> (_obj, options) { options[:form].present? } do |_obj, options|
        options[:form].service_form_id
      end
    end

    view :link_hash do
      fields :custom, :editable, :deleted, :required, :visible, :placeholder, :label, :type
      field :derived do |_field|
        true
      end
      field :reference do |field, options|
        { form_id: options[:form][:service_form_id], field_id: field.id }
      end
      field :link_field_options, name: :field_options
      association :choices, blueprint: ReferenceForm::ChoiceBlueprint, view: :link_hash
      association :fields, blueprint: ReferenceForm::FieldBlueprint, view: :link_nested_field_hash
    end

    view :link_nested_field_hash do
      include_view :link_hash
      field :id
    end
  end
end
