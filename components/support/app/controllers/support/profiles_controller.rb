class Support::ProfilesController < SupportController
  # need to add manage profile into system or check with shan
  before_action :require_user
  before_action :set_profile
  before_action :load_password_policy, only: :edit
  before_action :set_validatable_custom_fields, :set_required_fields, only: :update
  before_action :load_delegate, only: :edit

  def edit
    respond_to do |format|
      format.html { set_portal_page :profile_edit }
    end
  end

  def update
    if @profile.update(user_params)
      flash[:notice] = t(:'flash.profile.update.success')
      redirect_to action: :edit
    else
      logger.debug "error while saving #{@profile.errors.inspect}"
      set_portal_page :profile_edit
      render :action => :edit
    end
  end

  private

  def load_password_policy
    @password_policy = current_account.contact_password_policy
  end

  def load_delegate
    @delegate = current_user.delegation
  end

  def set_profile
    redirect_to edit_profile_path(current_user) if agent_qualify_for_day_pass?
    @profile = current_user
  end

  def set_required_fields # validation
    @profile.required_fields = { fields: current_account.contact_form.customer_required_contact_fields(is_assumed_user?),
                                  error_label: :label_in_portal }
  end

  def set_validatable_custom_fields
    if !is_assumed_user?
      @profile.validatable_custom_fields = {  fields: current_account.contact_form.all_custom_contact_fields,
                                              error_label: :label_in_portal }
    else
      @profile.validatable_custom_fields = {  fields: current_account.contact_form.custom_contact_fields,
                                              error_label: :label_in_portal }
    end
  end

  def user_params
    params[:user].permit(
      contact_form.customer_editable_default_fields(is_assumed_user?).map(&:name),
      avatar_attributes: [ :id, :_destroy, :content],
      custom_field: contact_form.customer_editable_custom_fields(is_assumed_user?).map(&:name)
    )
  end

  def contact_form
    @_contact_form ||= current_account.contact_form
  end
end
