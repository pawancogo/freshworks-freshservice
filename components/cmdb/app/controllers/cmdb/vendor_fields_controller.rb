# frozen_string_literal: true
class Cmdb::VendorFieldsController < Cmdb::ApplicationController

  include FormService::ControllerMethods
  include FormServiceControllerMethods
  include DefaultLocaleConcern
  include GlobalOnlyModuleValidationConcern

  skip_before_action :load_object, only: :update
  VENDOR_FIELD_LABELS = ['name','primary_contact', 'phone', 'mobile', 'email', 'description', 'address', 'country', 'state', 'city', 'zip']

  def index
    if active_fields
      render_view(blueprint, active_fields , 200 ,{ view: :private_api, root: :vendor_fields})
    end
  end

  private

  def admin_module
    true
  end

  def blueprint
    Cmdb::VendorFieldBlueprint
  end

  def default_field_labels
    labels = []
    VENDOR_FIELD_LABELS.each do |arr|
      labels.push(I18n.t('itil.vendor_fields.default_label.'+arr))
    end
    labels
  end

  def active_fields
    scoper.active_fields.select{ |f| f.deleted == false }
  end

  def update_form_meta
    scoper.reload
  end

  def scoper
    current_account.vendor_form
  end

  def feature_name
    :cmdb
  end

  def customize_param_hook(field_param)
    field_param[:column_type_blob] = true if field_param[:action] == 'create' && field_param[:type] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_phone_number]
    return if !field_param[:default] || !(field_param[:action] == 'delete' && default_field_labels.include?(field_param[:label]))
    field_param[:deleted] = false # we are not allowing to delete default fields
    field_param[:action] = 'update'
  end

  def customize_name_hook( field_param )
    return if !(field_param[:id].nil? || field_param[:name] == 'cf_')
    field_param[:name] = field_param[:label].gsub('-', '_').parameterize('_').blank? ? "cf_#{(Time.now.to_f * 1000000).to_i.to_s}" : "cf_#{field_param[:label].strip.gsub('-', '_').parameterize('_').downcase}"
  end
end
