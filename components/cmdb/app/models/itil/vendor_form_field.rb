#frozen_string_literal: true
class Itil::VendorFormField

  include ::Formserv::FormField
  include ::Formserv::CentralService

  inherits_field field_choice_class: 'Itil::VendorFormFieldChoice', form_id: 'vendor_form_id'

  include ::Formserv::FormFieldOverridableMethods
  include ::FormFieldConcerns::FieldConfiguration

  alias required_for_agent required

  before_save :trim_label, :if => Proc.new { label.length > 255 }

  after_save :hard_delete, :if => :deleted?

  central_publishable central_target: :vendor_form_field, blueprint: Cmdb::VendorFieldBlueprint, formserv: true


  def hard_delete
    SidekiqWorker.enqueue(FormservFieldsDelete,{:field_id => self.id, :column_name => self.column_name, :mod => "vendor"})
  end

  [:label, :placeholder].each do |elem|
    define_method("#{elem}") do
      transl_key = "default_#{elem}"
      value = instance_variable_get("@name")
      default_value = elem.eql?(:label) ? I18n.t("itil.vendor_fields.#{transl_key}.#{value}") : I18n.t("itil.vendor_fields.#{"default_placeholder"}", :value => self.label)
      default? ? default_value  : instance_variable_get("@#{elem}")
    end
  end

  def get_choice(id)
    choices.find do |item|
      item.id == id.to_s
    end&.value
  end

  def decimal?
    type == self.class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal]
  end

  def parse_field_type
    field_type.to_s.sub('custom_', '')
  end

  def collect_properties_v2(options = {})
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params
  end

  private

  def config_module_type
    :VendorFieldConfiguration
  end
end
