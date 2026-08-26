module Support::ProfilesHelper

  include UserEmailsHelper
  include Cmdb::LocationsHelper

  def freshid_fields
    current_account.contact_form.freshid_fields
  end

  def visible_non_freshid_fields
    if !is_assumed_user?
      current_account.contact_form.all_non_freshid_fields.select(&:visible_in_portal)
    else
      current_account.contact_form.non_freshid_fields.select(&:visible_in_portal)
    end
  end

  def customer_visible_fields
    current_account.contact_form.customer_visible_contact_fields(is_assumed_user?)
  end

  def render_as_list form_builder, field
    field_value = (field_value = @profile.safe_send(field.name)).blank? ? field.default_value : fetch_field_value(field, field_value)
    return if (!field.editable_in_portal && field_value.blank? )
    if current_account.freshid_org_v2_enabled? && field.name.eql?("email".freeze)
      return unless form_builder.object.emails.length > 1
      label = t('js_translations.secondary_emails')
      required = false
    else
      label = field.label_in_portal
      required = field.required_in_portal
    end
      field_value = Time.zone.local_to_utc(field_value) if field.field_type.eql?(:custom_date) && field_value.present?
      UserEmailsHelper::FreshdeskDomElement.new(form_builder, :user, :profile, field, label,
      field.dom_type, required, field.editable_in_portal, field_value, '', '', {account: current_account}).construct
  end

  def fetch_field_value(field, field_value)
    return @profile.departments.map(&:name).join(", ") if field.field_type.eql?(:default_department)
    return @profile.location_name if field.field_type.eql?(:default_location_id)
    return I18n.name_for_locale(@profile.language) if field.field_type.eql?(:default_language) && !field.editable_in_portal
    return I18n.t("account.time_format.#{field_value}") if field.field_type.eql?(:default_time_format) && !field.editable_in_portal
    field_value
  end

  def requested_documents
    user_documents = current_user.catalog_requested_documents.active.with_ticket_documents_context.order(created_at: :desc)
    RequestedDocumentBlueprint.render_as_json(user_documents, view: :requested_documents)
  end
end
