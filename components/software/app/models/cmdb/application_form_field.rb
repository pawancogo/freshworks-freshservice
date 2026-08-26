# frozen_string_literal: true
class Cmdb::ApplicationFormField
  include ::Formserv::FormField
  include ::Formserv::CentralService

  inherits_field field_choice_class: 'Cmdb::ApplicationFormFieldChoice', form_id: 'application_form_id'
  alias required_for_agent required

  include ::Formserv::FormFieldOverridableMethods
  include ::FormFieldConcerns::FieldConfiguration

  before_save :trim_label, if: Proc.new { label.length > 255 }
  after_save :hard_delete, if: :deleted?

  central_publishable central_target: :cmdb_application_form_field, blueprint: Software::ApplicationFormFieldBlueprint, formserv: true

  [:label, :placeholder].each do |elem|
    define_method("#{elem}") do
      transl_key = name
      transl_key += "_placeholder" if elem == :placeholder
      return (name.blank? || (name =~ /^cf/) || custom?) ? instance_variable_get("@#{elem}") : I18n.t("itil.application_fields.default_fields.#{transl_key}")
    end
  end

  def hard_delete
    super({mod: 'cmdb_application', klass: 'Cmdb::ApplicationFieldData', klass_text_field: 'Cmdb::ApplicationTextFieldData'})
  end

  def collect_properties_v2(options = {})
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params
  end

  private

  def config_module_type
    :SoftwareFieldConfiguration
  end
end
