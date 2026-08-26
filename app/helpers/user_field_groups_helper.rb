# frozen_string_literal: true
module UserFieldGroupsHelper
  private

  def ordered_user_field_groups(fields)
    user_field_groups = Account.current.user_field_groups_from_cache
    ordered_user_field_groups = []
    ordered_user_field_groups << user_field_groups.find { |group| group.name == UserFieldGroup::BASIC_INFORMATION_GROUP_NAME }
    ordered_user_field_groups << user_field_groups.find { |group| group.name == UserFieldGroup::ADDITIONAL_INFORMATION_GROUP_NAME }
    custom_field_group_ids = fields.map { |field| field['user_field_group_id'] }.uniq - ordered_user_field_groups.map(&:id)
    custom_field_group_ids.each do |custom_field_group_id|
      ordered_user_field_groups << user_field_groups.find { |group| group.id == custom_field_group_id }
    end
    ordered_user_field_groups
  end

  def accessible_user_dropdown_fields
    ( !Account.current.old_sandbox? && User.current.privilege?(:manage_restricted_field_group_placeholders) ) ? current_account.contact_form.all_custom_fields_by_type([:custom_dropdown]) : current_account.contact_form.custom_dropdown_contact_fields
  end

  def accessible_user_string_fields
    ( !Account.current.old_sandbox? && User.current.privilege?(:manage_restricted_field_group_placeholders) ) ? current_account.contact_form.all_custom_fields_by_type([:custom_text, :custom_phone_number]) : current_account.contact_form.custom_string_contact_fields
  end
end
