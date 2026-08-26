module Itil::FieldTemplatesHelper
  include Itil::RouteHelper
  def field_templates_list(mod = nil)
    fields = [['ticket_fields', t('itil.field_template.ticket_fields'), resource_locator('ticket_fields', :index), 'Ticket Fields'],
              ['problem_fields', t('itil.field_template.problem_fields'), resource_locator('problem_fields', :index), 'Problem Fields'],
              ['change_fields', t('itil.field_template.change_fields'), resource_locator('change_fields', :index), 'Change Fields'],
              ['release_fields', t('itil.field_template.release_fields'), resource_locator('release_fields', :index), 'Release Fields']].freeze
    if mod
      field = fields.detect { |x| x[0].include?(mod) }
      field[1] = t("itil.field_template.#{mod}_form")
      fields = [
        field,
        ['task_fields', t("itil.field_template.#{mod}_task_form"), "", 'Task Form']
      ]
    end
    ul allowed_fields(fields).map.with_index { |t, i|
    classes = []
    classes << 'first' if i == 0
    classes << 'active' if i == 1 && mod

    content_tag(:li, class: classes.join(' ')) do
        link_to("##{t[0]}", {
        "data-remote-load" => t[2],
        'data-module' => t[3],
        id: "#{t[0]}Tab",
        rel: "custom_field_tab_titles"
        }) do
          safe_join([t[1].to_s, content_tag(:div, '', class: 'activity-indicator')])
        end
    end
    }, class: "tabs", "data-tabs" => "tabs"
  end

  def allowed_fields(fields)
    return fields unless User.current.business_agent? || !Workspace.current.itil_enabled?
    fields.select { |field| field[0] == 'ticket_fields' || field[0] == 'task_fields' }
  end

  def allowed_module_names
    return CommonConstants::SCOPE_MODULES unless User.current.business_agent? || !Workspace.current.itil_enabled?
    return [:ticket]
  end
end
