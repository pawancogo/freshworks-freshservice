# frozen_string_literal: true
module ContactFieldsConcern
  extend ActiveSupport::Concern

  def contact_fields_list(user_field_group_view = :private_api, include_user_field_data = true)
    requester_fields = (!current_account.old_sandbox?) ? current_user.viewable_contact_fields : current_account.contact_form.contact_fields
    view = private_api? ? :private_api : :public_api
    json_response = ContactFieldBlueprint.render(requester_fields, view: view, root: :requester_fields, current_account: Account.current)
    if !current_account.old_sandbox? && include_user_field_data
      json_hash = JSON.parse(json_response)
      user_field_groups = current_user.permissible_field_groups
      json_hash['user_field_groups'] = JSON.parse(UserFieldGroupBlueprint.render(user_field_groups, view: user_field_group_view))
      json_response = json_hash.to_json
    end
    json_response
  end
end
