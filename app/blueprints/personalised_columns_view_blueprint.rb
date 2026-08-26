class PersonalisedColumnsViewBlueprint < ApplicationBlueprint
  view :table_ui_headers do
    field :name
    field :position
    field :nested
    field :selected
    field :fixed
    field :field_type
    field :date_only
    field :frozen, default: false
    field :label do |obj|
      label, custom = obj[:label], obj[:custom]
      custom_label_feature = obj[:custom_label_feature]
      label = Account.current.features_included?(custom_label_feature) ? obj[:custom_label] : label if custom_label_feature
      label.present? ? (custom ? CustomTranslate.label(label) : I18n.t(label, default: label)) : label
    end
  end

  view :common_headers do
    include_view :table_ui_headers
    field :association, name: :include
    field :default, default: false
    field :key
  end

  view :sort_headers do
    field :is_sortable, default: false
    field :sort_key, default: nil
  end

  view :ticket_table_headers do
    include_view :common_headers
    field :label do |obj|
      MspHashLocaleExtractor.extract(:label, obj, nil, i18n_path: 'ticket_fields.form_fields', column: :label, locale_options: { default: obj[:label] })
    end
    include_view :sort_headers
  end

  view :problem_table_headers do
    include_view :common_headers
    field :label do |obj|
      ItilMspHashLocaleExtractor.extract(:label, obj, nil, i18n_path: 'problem_fields.fields', column: :label, locale_options: { default: obj[:label] })
    end
  end

  view :change_table_headers do
    include_view :common_headers
    field :label do |obj|
      ItilMspHashLocaleExtractor.extract(:label, obj, nil, i18n_path: 'change_fields.fields', column: :label, locale_options: { default: obj[:label] })
    end
    include_view :sort_headers
  end

  view :release_table_headers do
    include_view :common_headers
    field :label do |obj|
      ItilMspHashLocaleExtractor.extract(:label, obj, nil, i18n_path: 'release_fields.fields', column: :label, locale_options: { default: obj[:label] })
    end
    include_view :sort_headers
  end

  view :task_table_ui_headers do
    include_view :table_ui_headers
    field :key
  end

  view :onboarding_request_table_ui_headers do
    include_view :table_ui_headers
    field :key
  end

  view :offboarding_request_table_ui_headers do
    include_view :table_ui_headers
    field :key
  end

  view :post_incident_report_table_ui_headers do
    include_view :table_ui_headers
    field :key
  end

  view :journey_request_table_ui_headers do
    include_view :table_ui_headers
    field :key
    include_view :sort_headers
  end

  view :journey_request_activity_table_ui_headers do
    include_view :table_ui_headers
    field :key
    include_view :sort_headers
  end

  view :workspace_table_headers do
    include_view :common_headers
    include_view :sort_headers
  end

  view :entity_table_headers do
    include_view :common_headers
  end
end
