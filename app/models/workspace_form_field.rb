# frozen_string_literal: true

class WorkspaceFormField
  include ::Formserv::FormField
  include ::Formserv::CentralService

  inherits_field field_choice_class: 'WorkspaceFormFieldChoice', form_id: 'workspace_form_id'
  alias_method :required_for_agent, :required
  alias_method :field_name, :name

  include ::Formserv::FormFieldOverridableMethods

  before_save :trim_label, if: proc { label.length > 255 }
  after_save :hard_delete, if: :deleted?

  central_publishable central_target: :workspace_field, blueprint: WorkspaceFormFieldBlueprint, formserv: true

  FIELD_NAME_LABEL_TRANSLATION = { # TBD - Update in I18 non english yml
                                    name: 'itil.workspace.form_fields.client_form_fields.label.name',
                                    state: 'itil.workspace.form_fields.client_form_fields.label.state',
                                    description: 'itil.workspace.form_fields.client_form_fields.label.description',
                                    client_form_fields: 'itil.workspace.form_fields.client_form_fields.label.section',
                                    email_domain: 'itil.workspace.form_fields.email_domain.label.domain',
                                    portal: 'itil.workspace.form_fields.email_domain.label.portal',
                                    email_domains: 'itil.workspace.form_fields.email_domain.label.section',
                                    p_c_first_name: 'itil.workspace.form_fields.primary_contact.label.first_name',
                                    p_c_last_name: 'itil.workspace.form_fields.primary_contact.label.last_name',
                                    p_c_email: 'itil.workspace.form_fields.primary_contact.label.email',
                                    p_c_phone: 'itil.workspace.form_fields.primary_contact.label.phone',
                                    primary_contact: 'itil.workspace.form_fields.primary_contact.label.section',
                                    loc_name: 'itil.workspace.form_fields.location.label.name',
                                    loc_contact_name: 'itil.workspace.form_fields.location.label.contact_name',
                                    loc_phone: 'itil.workspace.form_fields.location.label.phone',
                                    loc_address: 'itil.workspace.form_fields.location.address.label.address1',
                                    loc_country: 'itil.workspace.form_fields.location.address.label.country',
                                    loc_state: 'itil.workspace.form_fields.location.address.label.state',
                                    loc_city: 'itil.workspace.form_fields.location.address.label.city',
                                    loc_zipcode: 'itil.workspace.form_fields.location.address.label.zipcode',
                                    location: 'itil.workspace.form_fields.location.label.section'
  }.deep_freeze

  FIELD_NAME_PLACEHOLDER_TRANSLATION = {
                                      name: 'itil.workspace.form_fields.client_form_fields.placeholder.name',
                                      description: 'itil.workspace.form_fields.client_form_fields.placeholder.description',
                                      email_domain: 'itil.workspace.form_fields.email_domain.placeholder.domain',
                                      email_domains: 'itil.workspace.form_fields.email_domain.placeholder.portal',
                                      loc_address: 'itil.workspace.form_fields.location.address.placeholder.address1',
  }.deep_freeze

  def label
    if name.blank? || (name =~ /^cf/) || custom?
      @label
    else
      I18n.t(FIELD_NAME_LABEL_TRANSLATION[name.to_sym])
    end
  end

  def placeholder
    if name.blank? || (name =~ /^cf/) || custom?
      @placeholder
    else
      FIELD_NAME_PLACEHOLDER_TRANSLATION[name.to_sym].present? ? I18n.t(FIELD_NAME_PLACEHOLDER_TRANSLATION[name.to_sym]) : ''
    end
  end

  def multi_select_field?
    field_type.eql?(:custom_multi_select_dropdown)
  end

  def all_lookup_field?
    false
  end

  def choices_hash(t_flag = false)
    return {} unless choices # Return an empty hash if choices is nil or undefined

    case field_type
    when :custom_dropdown, :custom_multi_select_dropdown
      choices.each_with_object({}) do |choice, hash|
        hash[choice.id] = t_flag ? CustomTranslate.label(choice.value) : choice.value
      end
    else
      {}
    end
  end

  def hard_delete
    super({mod: 'workspace', klass: 'WorkspaceFormFieldData', klass_text_field: 'WorkspaceFormFieldTextData'})
  end

  def choices_id_to_value
    @choices_id_to_value ||= choices.each_with_object({}) { |choice, res| res[choice.id.to_i] = choice.value }
  end

  def choices_value_to_id
    @choices_value_to_id ||= choices_id_to_value.invert
  end

  def field_display_name
    name.to_s.sub(/^cf_/, '')
  end

  def translated_choices
    choices.collect { |choice| [choice.id, CustomTranslate.label(choice.value)] }
  end
end
