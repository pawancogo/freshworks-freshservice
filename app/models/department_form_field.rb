class DepartmentFormField
  include ::Formserv::FormField
  include ::Formserv::CentralService
  inherits_field field_choice_class: 'DepartmentFormFieldChoice',
                 form_id: 'department_form_id'

  include MspContentChange
  include ::FormFieldConcerns::FieldConfiguration

  alias custom_field_choices choices
  alias custom_field_choices_attributes= choices=
  alias default_field? default

  before_save :trim_label, :if => Proc.new { label.length > 255 }

  after_save :hard_delete, :if => :deleted?

  central_publishable central_target: :department_field, blueprint: Itil::DepartmentFieldBlueprint, formserv: true

  def persisted?
    true
  end

  def dom_type
    field_type_key = field_type.to_s
    field_type_key.slice!('custom_')
    field_type_key == 'dropdown' ? 'dropdown_blank' : field_type_key
  end

  def type= value
    if value.to_i == 0
      field_type_key = self.class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN["custom_#{value}".to_sym]
      value = field_type_key unless field_type_key.blank?
    end
    super value
  end

  def field_type
    self.class::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[type]
  end

  def action
    nil
  end

  def default_value
    ''
  end

  def bottom_note
    if name == 'domain_names'
      I18n.t("#{msp_content('account.department_domains_info')}")
    elsif name == 'head_name'
      I18n.t("#{msp_content('account.department_head_info')}")
    else
      ''
    end
  end

  def ui_choices
     @ui_choices ||= admin_choices.collect { |c| [CGI.unescapeHTML(c[:value]), c[:value].to_sym] }
  end

  def admin_choices
    choices.collect do |choice|
      { :id       => choice.id,
        :name     => choice.value,
        :value    => choice.value,
        :position => choice.position,
        :_destroy => choice._destroy
      }
    end
  end

  def collect_properties_v2(options = {})
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params
  end

  def required_for_agent
    self.required
  end

  def trim_label
    self.label = self.label[0..254]
  end

  def label
    if name.blank? || custom?
      @label
    else
      CustomTranslate.by_strategy("itil.departments.#{name}")
    end
  end

  def hard_delete
    SidekiqWorker.enqueue(FormservFieldsDelete,{:field_id => self.id, :column_name => self.column_name})
  end

  alias field_name name
  alias required_for_agent required

  alias_attribute :title, :label

  private

  def config_module_type
    :DepartmentFieldConfiguration
  end
end
