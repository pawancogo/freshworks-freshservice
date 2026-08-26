# frozen_string_literal: true
module UsersProfileHelper
  include UserFieldGroupsHelper

  private

  def agent_profile?
    @profile.present? && @profile.user.helpdesk_agent
  end

  def helpdesk_agent?
    @agent.present? || agent_profile?
  end

  def requester?
    !helpdesk_agent?
  end

  def self_user?
    current_user == get_user
  end

  def primary_workspace_id
    Workspace.primary_workspace_display_id
  end

  def freshid_fields
    is_assumed_user? ? Account.current.contact_form.contact_fields.select { |cf| cf.name.in?(ContactForm::freshid_fields_constant) } : current_user.viewable_freshid_fields
  end

  def non_freshid_fields
    is_assumed_user? ? Account.current.contact_form.contact_fields.reject { |cf| cf.name.in?(ContactForm::freshid_fields_constant) } : current_user.viewable_non_freshid_fields
  end

  def self_agent_custom_fields
    is_assumed_user? ? ::Account.current.contact_form.contact_fields.select { |cf| cf.custom_field? && cf.visible_in_agent_portal } : current_user.viewable_contact_fields_for_own_profile
  end

  def requester_form_contact_fields
    if !Account.current.old_sandbox?
      fields = is_assumed_user? ? Account.current.contact_form.contact_fields.reject { |cf| cf.name.in?(ContactForm::freshid_fields_constant) } : current_user.viewable_non_freshid_fields
      fields.reject do |field|
        # exclude non-editable custom fields with no value
        field.custom_field? && @editable_contact_field_names.exclude?(field.name) && get_user.send(field.name).blank?
      end
    else
      non_freshid_fields
    end
  end

  def get_user
    @profile.present? ? @profile.user : @agent.present? ? @agent.user : @user
  end

  def list_view_freshid_fields
    fields = freshid_fields.reject { |field| [:default_first_name, :default_last_name].include?(field.field_type) }
    if helpdesk_agent?
      fields.unshift(non_freshid_fields.detect { |field| field.field_type == :default_email })
    else
      fields
    end
  end

  def render_as_list(form_builder, field, break_all = false, render_empty_fields = false)
    return if requester? && %w(department_head change_department_head).include?(field.name) && @user.deleted?

    field_value = (field_value = get_user.send(field.name)).blank? ? field.default_value : field_value

    if form_builder.nil?
      render_field(field, field_value, break_all, render_empty_fields)
    else
      field_value = Time.zone.local_to_utc(field_value) if field.field_type.eql?(:custom_date) && field_value.present?
      render_field_for_form(form_builder, field, field_value)
    end
  end

  def render_field(field, field_value, break_all, render_empty_fields)
    if requester? && field.name.eql?('email'.freeze)
      render_user_email_field field
    elsif field_value.present?
      show_field(field, field_value, break_all)
    elsif render_empty_fields
      show_empty_field(field, nil, break_all);
    end
  end

  def show_field(field, field_value, break_all)
    field_value = I18n.name_for_locale(field_value) if field.field_type == :default_language
    field_value = CGI.unescapeHTML(field_value) if field.field_type == :custom_dropdown
    field_value = field_value ? I18n.t('plain_yes') : I18n.t('plain_no') if field.dom_type == :checkbox
    field_value = formated_date field_value, {format: :short_day_separated, include_year: true} if field.dom_type == :date
    field_value = h(field_value).gsub(/\n/, '<br />').html_safe if field.dom_type == :paragraph
    head = content_tag(:p, CGI.unescapeHTML(field.label), class: 'field-label break-word')
    content_tag(:li, (head + get_content_tag(field.dom_type, field_value, break_all)), class: 'show-field')
  end

  def get_content_tag(dom_type, field_value, break_all)
    case dom_type
      when :url
        href_val = is_valid_url?(field_value) ? field_value : 'javascript:void(0);'
        content_tag(:a, field_value, href: href_val, target: '_blank', class: 'field-value ellipsis', rel: 'noreferrer')
      when :phone_number
        content_tag(:p, field_value, class: 'field-value can-make-calls break-word', 'data-phone-number': field_value,
          'data-contact-id': @user.present? ? @user.id : nil,
          'data-deleted': @user.present? && @user.deleted)
      else
        content_tag(:p, field_value, class: (break_all ? 'field-value breakall' : 'field-value break-word'))
    end
  end

  def show_empty_field(field, field_value, break_all = false)
    if field.dom_type == :checkbox
      field_value = I18n.t('plain_no')
    else
      field_value = '-'
    end
    head = content_tag(:p, CGI.unescapeHTML(field.label), class: 'field-label break-word')
    content_tag(:li, (head + field_value), class: 'show-field')
  end

  def render_field_for_form(form_builder, field, field_value)

    if !Account.current.old_sandbox?
      editable = @editable_contact_field_names.include?(field.name)
    else
      editable = true
    end
    placeholder = field.dom_placeholder
    bottom_note = field.bottom_note

    if agent_profile?
      if !Account.current.old_sandbox?
        editable = editable && field.editable_in_agent_portal
      else
        editable = field.editable_in_agent_portal
      end
      placeholder = ''
      bottom_note = ''
    end

    return if !editable && field_value.blank?

    params = [form_builder, :user, entity, field, lable_for_form(field), field.dom_type, required_for_form(field), editable, field_value, placeholder, bottom_note,
        { account: current_account }]
    UserEmailsHelper::FreshdeskDomElement.new(*params).construct
  end

  # to suppress rubocop issue - 'Assignment Branch Condition size for render_field_for_form is too high'

  def entity
    agent_profile? ? :profile : helpdesk_agent? ? :agent : :contact
  end

  def lable_for_form(field)
    if agent_profile?
      field.label_in_portal
    elsif requester? && (field.name.eql?('email') && current_account.freshid_org_v2_enabled?)
      t('js_translations.secondary_emails')
    else
      field.label
    end
  end

  def required_for_form(field)
    agent_profile? ? field.required_in_agent_portal : helpdesk_agent? ? field.required_for_admin : get_required(field)
  end

  def fields_by_group_id(fields)
    fields.group_by { |field| field[:user_field_group_id] }
  end
end
