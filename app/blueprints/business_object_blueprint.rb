class BusinessObjectBlueprint < ApplicationBlueprint
  include Itil::BusinessObject::BoConstants

  view :summary do
    fields :id, :title
  end

  view :id_name_view do
    fields :id, :name
  end

  view :index do
    include_view :summary
    fields :description, :updated_at
    association :last_updated_user, blueprint: UserBlueprint, view: :summary
  end

  view :list_fields_std_object do
    fields :id, :name, :label, :lego_id
  end

  view :list_fields_custom_objects do
    field :id
    field :lego_entity_id, name: :lego_id
    field :title, name: :label
    field :source_id do |_custom_objects, _options|
      LOOKUP_ID_BY_NAME[:custom_object]
    end
  end

  view :tpcr_dropdown_api do
    include_view :id_name_view
    field :label
    field :is_dependent_field do |obj, _option|
      Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(obj.field_type)
    end
    field :is_custom do |obj, _option|
      TPCR_CUSTOM_DD.include?(obj.field_type)
    end
    field :is_category_dep_dd do |obj, _option|
      Helpdesk::TicketField::DEFAULT_CATEGORY.eql?(obj.field_type)
    end
  end

  view :requester_dropdown_api do
    include_view :id_name_view
    field :label
  end

  view :field_source_type do
    include_view :id_name_view
    field :label
  end

  view :custom_dd_requester_choices do
    field :display_id, name: :id
    field :value
  end

  view :default_dd_requester_choices do
    field :value, name: :id
    field :name, name: :value
  end

  view :tpcr_custom_picklist_values do
    field :display_id, name: :id
    field :value
  end

  view :tpcr_default_picklist_values do
    fields :id, :value
  end

  view :id_name_label_view do
    include_view :id_name_view
    field :label
  end

  view :service_catalog_fields do
    include_view :id_name_label_view
    field :is_dependent_field do |obj, _option|
      obj.field_type.eql?('nested_field')
    end
  end

  view :service_catalog_shared_fields do
    include_view :id_name_label_view
    field :is_dependent_field do |obj, _option|
      obj.field_type.eql?('nested_field')
    end
    association :fields, blueprint: self, view: :service_catalog_shared_fields_nested, if: ->(_name, obj, _options) { obj.field_type.eql?('nested_field') }
  end

  view :service_catalog_shared_fields_nested do
    fields :id, :name, :label
  end

  view :list_catalog_items do
    field :id
    field :name, name: :label
  end

  view :record_view do
    fields :id, :data
    field :version do |record, _option|
      record.version if Current.private_api?
    end
  end

  view :public_record_view do
    fields :data
  end

  view :public_bo_field do
    fields :name, :label

    field :type, if: ->(_name, obj, _opt) { obj[:parent_id].blank? } do |obj, _opt|
      ft = obj.dig(:field_options, :field_type)
      if ft.present?
        ft.eql?("1") ? 'lookup' : 'dropdown'
      else
        obj[:type].downcase
      end
    end

    field :required

    association :fields, blueprint: BusinessObjectBlueprint, view: :public_bo_field, if: ->(_name, obj, _opt) { obj[:fields] }

    field :choices

    field :meta do |obj, _opt|
      sn = obj.dig(:meta, :source_name)
      obj[:meta][:source_name] = "all_users" if sn && sn.eql?(:requester)
      obj[:meta]&.select { |k, _v| !k.eql?(:is_custom) }
    end
  end

  view :public_bo do
    fields :id, :name, :title, :description, :workspace_id
    association :fields, blueprint: BusinessObjectBlueprint, view: :public_bo_field do |obj, _opt|
      mfs = META_FIELDS.map { |f| f[:name] }

      obj[:fields].select { |f| mfs.exclude?(f[:name]) }
    end

    field :meta
  end

  view :public_index do
    include_view :summary
    fields :description, :updated_at, :workspace_id
    association :last_updated_user, blueprint: UserBlueprint, view: :summary, name: :last_updated_by
  end

  view :ci_types do
    field :id
    field :label, name: :value
  end

  view :config_export do
    fields :title, :description, :id_field
    association :lego_fields, blueprint: LegoFieldBlueprint, view: :config_export, name: :fields
    field :lego_form_options, name: :form_options
  end

  view :config_dependencies do
    association :lego_fields, blueprint: LegoFieldBlueprint, view: :config_dependencies
    transform InstanceManagement::DependencyTransformer
  end
end
