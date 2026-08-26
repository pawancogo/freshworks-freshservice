#frozen_string_literal: true
class Pom::PurchaseOrderFormField
  include ::Formserv::FormField
  include ::Formserv::CentralService
  include Pom::Constant

  inherits_field field_choice_class: 'Pom::PurchaseOrderFormFieldChoice', form_id: "purchase_order_form_id"

  include ::Formserv::FormFieldOverridableMethods
  include ::FormFieldConcerns::FieldConfiguration

  alias required_for_agent required

  before_save :trim_label, if: Proc.new { label.length > 255 }

  after_save :hard_delete, if: :deleted?

  central_publishable central_target: :purchase_order_field, blueprint: Pom::PurchaseOrderFieldBlueprint, formserv: true

  def hard_delete
    SidekiqWorker.enqueue(Pom::FormservFieldsDelete, { field_id: id, column_name: column_name, mod: "purchase_order" })
  end

  [:label, :placeholder].each do |elem|
    define_method("#{elem}") do
      transl_key = "default_#{elem}"
      value = instance_variable_get("@name")
      if value == "department" && Account.current.msp_enabled?
        value = "company"
      end
      default_value = I18n.t("purchase_orders.fields.#{transl_key}.#{value}")
      default? ? default_value : instance_variable_get("@#{elem}")
    end
  end
  [:name].each do |elem|
    define_method("#{elem}") do
      value = instance_variable_get("@name")
      default? ? PO_DEFAULT_FIELD_NAME_MAPPING[value.to_sym] : value
    end
  end

  def collect_properties_v2(options = {})
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params
  end

  private

  def config_module_type
    :PurchaseOrderFieldConfiguration
  end
end
