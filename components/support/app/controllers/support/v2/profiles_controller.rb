# frozen_string_literal: true
class Support::V2::ProfilesController < Support::V2::BaseController
  include UserFieldGroupsHelper

  before_action :check_agent

  # GET /support/v2/profiles/:id/edit
  def edit
    render_response(payload: edit_payload)
  end

  # PUT /support/v2/profiles/:id
  def update
    set_required_fields
    set_validatable_custom_fields
    remove_noneditable_fields_in_params
    return render_response( payload: update_payload ) if current_user.update(user_params)
    render_response( payload: current_user.errors, status: :unprocessable_entity )
  end

  private

  # SHOW METHODS - START
  def edit_payload
    portal_features.include?(:fresh_id_v2) ? freshid_json : user_json
  end

  # payload has (avatar_url,freshid_fields, non freshid fields, freshid_url)
  def freshid_json
    if !Account.current.old_sandbox?
      user_field_groups_json = UserFieldGroupBlueprint.render_as_json(ordered_user_field_groups(non_freshid_json), view: :basic)
      current_user.as_blueprint(view: :support_freshid).merge!({
                                                                 fields: non_freshid_fields,
                                                                 user_field_groups: user_field_groups_json,
                                                                 freshid_url: Freshid::V2::UrlGenerator.profile_url('')
                                                               })
    else
      current_user.as_blueprint(view: :support_freshid).merge!({
                                                                 fields: non_freshid_fields,
                                                                 freshid_url: Freshid::V2::UrlGenerator.profile_url('')
                                                               })
    end
  end

  # payload has (avatar_url, delegate approvals, fields, password policy)
  def user_json
    current_user.as_blueprint.merge!({
                                       fields: blueprint(portal_fields),
                                       password_policy: password_policy
                                     })
  end

  def password_policy
    current_account.contact_password_policy_from_cache.configs
                   .slice('minimum_characters', 'cannot_be_same_as_past_passwords')
  end

  def portal_fields
    @_fields ||= current_account.contact_form.customer_visible_contact_fields(is_assumed_user?)
  end

  def freshid_fields
    if !Account.current.old_sandbox?
      @_freshid_fields ||= current_account.contact_form.support_portal_freshid_fields
    else
      @_freshid_fields ||= current_account.contact_form.freshid_fields
    end
  end

  # TODO - can be refactored - start
  # secondary_email is not part of contact form fields. Hence, added explicitly
  def non_freshid_fields
    non_freshid_json.insert(1, secondary_email_field)
  end

  def non_freshid_json
    @_non_freshid_json ||= blueprint(portal_fields - freshid_fields)
  end

  def secondary_email_field
    fields_json = (!Account.current.old_sandbox?) ? blueprint(freshid_fields) : non_freshid_json
    email_obj = fields_json.find { |i| i['name'].eql?('email') }.dup
    email_obj['name'] = 'secondary_email'
    email_obj['label'] = I18n.t('js_translations.secondary_emails')
    email_obj['value'] = current_user.secondary_emails
    email_obj['required'] = false
    email_obj
  end
  # TODO - can be refactored - end

  def blueprint(fields, view: :support)
    UserFieldBlueprint.render_as_json(fields, view: view, user: current_user, current_account: Account.current)
  end
  # SHOW METHODS - END

  # UPDATE METHODS - START
  def profile_field_names
    @_profile_field_names ||= current_account.contact_form.customer_noneditable_contact_fields(is_assumed_user?).map(&:name)
  end

  def user_params
    params.require(:user).permit(:first_name, :last_name, :job_title, :phone, :mobile,
                                 :email, :time_zone, :time_format, :language, :location_id,
                                 :address,
                                 avatar_attributes: [params[:user][:avatar_attributes].try(:keys)],
                                 custom_field: [params[:user][:custom_field].try(:keys)])
  end

  def set_required_fields
    current_user.required_fields = { fields: current_account.contact_form.customer_required_contact_fields(is_assumed_user?),
                              error_label: :label_in_portal }
  end

  def set_validatable_custom_fields
    if !is_assumed_user?
      current_user.validatable_custom_fields = { fields: current_account.contact_form.all_custom_contact_fields,
                                        error_label: :label_in_portal }
    else
      current_user.validatable_custom_fields = { fields: current_account.contact_form.custom_contact_fields,
                                        error_label: :label_in_portal }
    end
  end

  def remove_noneditable_fields_in_params
    params[:user][:custom_field].extract! *profile_field_names if params[:user][:custom_field]
    params[:user].extract! *profile_field_names
  end

  # update payload has (fields, avatar_url) only
  def update_payload
    current_user.as_blueprint(view: :support)
  end
  # UPDATE METHODS - END

  def agent_redirect_url
    edit_profile_path(current_user)
  end
end
