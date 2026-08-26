# frozen_string_literal: true

class Pom::PurchaseOrderFieldsController < Pom::ApplicationController

  include Pom::FormservControllerMethods
  include DefaultLocaleConcern
  include GlobalOnlyModuleValidationConcern
  skip_before_action :load_object, only: :update

  PO_FIELD_LABELS = %w(name po_number vendor expected_delivery_date shipping_billing_address currency department company currency_country workspace_id)
  def index
    if active_fields
      render_view(blueprint, active_fields, 200, {view: :get_update_api, root: :purchase_order_fields})
    end
  end

  def update
    error_messages = []
    begin
      form_params = retrieve_parsed_params(JSON.parse(params[cname]["purchase_order_fields"].to_json), JSON.parse(params[cname]["form_options"].to_json), Pom::PurchaseOrderFormField)
      scoper.form_options = form_params.delete(:form_options)
      scoper.update(form_params) if form_params[:fields].length > 0
      if scoper.errors.messages.any?
        form_error = scoper.errors.messages
        if form_error[:fields].present?
          error_messages = form_error[:fields].first.is_a?(String) ? JSON.parse(form_error[:fields].first) : [form_error[:fields].first]
        elsif form_error[:save].present?
          error_messages = form_error[:save].collect {|h| h[:developerMessage]}
        end
        error_messages.map! do |msg|
          if msg[:developerMessage] =~ /already exists/
            field_name = msg[:developerMessage].split(/'/)[-2] # Select Block
            # Error needs to be rendered based on label or name. Incase of default fields, retrieve labels
            custom_err, error_field_label = default_field_labels.include?(field_name) ? ["default_field_update_error", scoper.fields.detect { |field| field.id.blank? && field.label == field_name }.try(:label)] :
                                                ["name_already_exists", scoper.fields.detect { |field| field.id.blank? && field.name == field_name }.try(:label)]
            msg = I18n.t("js_translations.employee_onboarding.errors.#{custom_err}",field_name: error_field_label)
          elsif msg.to_s.include?("Max custom fields reached") # [{:cf_d6=>["Max custom fields reached"]}]
            msg = "#{msg.keys.first.to_s.sub("cf_", "")} - #{msg.values.first.first}"
          end
        end
      else
        update_form_meta
      end
    rescue => e
      NewRelic::Agent.notice_error(e, {:account => current_account.id} )
      error_messages = [I18n.t("js_translations.employee_onboarding.save_failure")]
    end
    unless error_messages.present?
      render_view(blueprint, active_fields , 200 ,{ view: :get_update_api, root: :purchase_order_fields})
    else
      error_msg = {}
      error_msg[:error_msg] = error_messages
      render_service_errors(error_msg, 400)
    end
  end

  def validate_params
    if params[cname]["purchase_order_fields"].length == 0
      error_msg = {}
      error_msg[:error_code] = "missing_params"
      error_msg[:error_msg] = "Your update call does not have any parameter. At least one field is required."
      render_service_errors(error_msg, 400)
    end
    validate_permit_params
    active_field_names = active_fields.map { |i| i.name.starts_with?("cf_") ? i.name[3..-1] : i.name }.concat(po_field_labels).concat(active_fields.map { |i| i.label.strip.parameterize('_') })
    params[cname]["purchase_order_fields"].each { |field|
      validator = Pom::PurchaseOrderFieldsValidation.new(field, active_field_names)
      unless validator.valid?
        render_custom_errors(validator, true)
        break
      end
    }
    validator = Pom::PurchaseOrderFormValidation.new(params[cname])
    render_custom_errors(validator, true) if !validator.valid?
  end

  private

  def po_field_labels
    PO_FIELD_LABELS
  end

  def admin_module
    true
  end

  def permissible(workspace_id, permissible_workspace_ids)
    return super unless [:index].include?(action)
    (workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? permissible_workspace_ids.present? : permissible_workspace_ids.include?(workspace_id)
  end

  def validate_permit_params
    params[cname]["purchase_order_fields"].each{ |field|
      field.permit(Pom::Constant::PO_CUSTOM_FIELDS_ATTRIBUTES)
    }
    params[cname]["form_options"]&.permit(Pom::Constant::PO_PERMIITED_FORM_OPTIONS)
  end

  def blueprint
    Pom::PurchaseOrderFieldBlueprint
  end

  def default_field_labels
    po_field_labels.map { |field| I18n.t("purchase_orders.fields.default_label.#{field}") }
  end

  def active_fields
    scoper.active_fields.select { |f| f.deleted == false and f.visible == true }
  end

  def update_form_meta
    scoper.reload
  end

  # def accessible_permit_keys
  #   [:purchase_order_fields, :fields, form_options: [:unique_attributes, :show_approval_in_pdf]]
  # end

  def scoper
    current_account.purchase_order_form
  end

  def feature_name
    :purchase_order
  end

  def set_locale
    super if Current.private_api?
  end
end
