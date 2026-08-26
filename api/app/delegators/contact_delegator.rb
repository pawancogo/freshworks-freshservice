class ContactDelegator < BaseDelegator
  include ActiveRecord::Validations
  include Users::Helper

  validates :custom_field, custom_field: { custom_field: {
    validatable_custom_fields: proc { Account.current.contact_form.custom_drop_down_fields },
    drop_down_choices: proc { Account.current.contact_form.custom_dropdown_field_choices.each_with_object({}) { |(key, array_values), obj| obj[key.to_s] = array_values.map { |value| CGI.unescapeHTML(value) } } },
    required_attribute: proc { |x| x.get_required_attribute }
  }
  }

  validate :user_emails_validation, if: -> { @user_emails }
  validate :department_ids_validation, if: -> { @department_ids }
  validate_for_account :validate_department_id_and_workspace_mapping, mode: :msp
  validate_for_account :belongs_to_workspace_ids_validation, mode: :msp
  validate :validate_active_requester, if: -> { @department_ids && @item.deleted? }
  validate :view_dept_assoc_tkts_or_chngs, if: -> { (@department_head || @dept_assoc_changes) && !errors.include?(:department_ids) }
  validate :validate_reporting_manager_id, if: -> { @reporting_manager_id }
  validate :validate_location_id, if: -> { @location_id }
  validate :validate_uniqueness_of_external_id, if: -> { @external_id && (external_id_changed? || @item.external_id != @external_id) }
  validate_for_account :ticket_workspace_head_validation, mode: :msp
  validate_for_account :ticket_workspace_head_ids_validation, mode: :msp
  validate_for_account :validate_reporting_manager_workspace_mapping, mode: :msp
  validate_for_account :validate_location_workspace_mapping, mode: :msp

  def initialize(params, item)
    @is_update = params[:is_update]
    @user_emails = params[:user_emails]
    @secondary_emails = params[:secondary_emails]
    @primary_email = params[:primary_email]
    @department_ids = params[:department_ids] 
    @department_head = params[:department_head] if params[:department_head] == true
    @dept_assoc_changes = params[:change_department_head] if params[:change_department_head]
    @reporting_manager_id = params[:reporting_manager_id]
    @location_id = params[:location_id]
    @workspace_ids = params[:belongs_to_workspace_ids].to_a
    @user_id = item.try(:id)
    @external_id = params[:external_id]
    check_params_set(params[:custom_fields]) if ParamsHelper.hash_like?(params[:custom_fields])
    @item = item
    @skip_mandatory_fields_validation = params[:skip_mandatory_fields_validation]
    @ticket_workspace_head_ids = params[:ticket_workspace_head_ids]
    @ticket_workspace_head = params[:ticket_workspace_head]
    super(item)
  end

  def user_emails_validation
    # Find out the emails that are not associated to the current user
    invalid_secondary_emails = unassociated_emails - [@primary_email]
    if invalid_secondary_emails.any?
      errors.add(:secondary_emails, :email_already_taken, invalid_emails: "#{invalid_secondary_emails.join(', ')}")
    end
    if unassociated_emails.include?(@primary_email) || @secondary_emails.map(&:email).include?(@primary_email)
      errors.add(:primary_email, message: :"Email has already been taken")
    else
      if Account.current&.login_with_alias?
        validate_primary_email
        validate_secondary_emails
      end
    end
  end

  def department_ids_validation
    # we can't add this 'if statement' in the initialize as @department_ids is used in view_dept_assoc_tkts_or_chngs as well and will fail for cases like department_ids = []
    return if @department_ids.blank? 
    depts = Itil::Department.get_departments_by_ids(@department_ids.join(","), Account.current).map(&:first)
    diff = @department_ids - depts
    errors.add(:department_ids, :department, departments: diff.join(',')) if diff.any?
  end

  # msp mode restriction: allow only one department
  def validate_department_id_and_workspace_mapping
    return if @department_ids.blank?
    errors.add(:department_ids, message: I18n.t('department.department_ids.only_one_assigned')) if @department_ids.size > 1
    dept = Account.current.departments.find_by(id: @department_ids.first)
    is_same_workspace = @workspace_ids.include?(dept&.workspace_id)
    errors.add(:department_ids, message: I18n.t('department.department_ids.invalid_workspace')) unless is_same_workspace
  end

  # esm mode: below validation is skipped
  # msp mode: validating belongs_to_workspace_ids
  def belongs_to_workspace_ids_validation
    errors.add(:belongs_to_workspace_ids, message: CustomTranslate.by_strategy('contacts.belongs_to_workspace_ids.blank')) and return if @workspace_ids.blank?
    errors.add(:belongs_to_workspace_ids, message: CustomTranslate.by_strategy('contacts.belongs_to_workspace_ids.multiple')) and return if @workspace_ids.size > 1
    errors.add(:belongs_to_workspace_ids, message: I18n.t('contacts.belongs_to_workspace_ids.global_not_allowed')) and return if @workspace_ids.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    inactive_ids = @workspace_ids - Account.current.workspaces_from_cache.active_workspaces.map(&:display_id)
    errors.add(:belongs_to_workspace_ids, message: CustomTranslate.by_strategy('contacts.belongs_to_workspace_ids.inactive', value: inactive_ids)) if inactive_ids.any?
  end

  def ticket_workspace_head_validation
    return if @ticket_workspace_head.nil?

    errors.add(:can_see_all_tickets_from_associated_workspaces, message: CustomTranslate.by_strategy('contacts.ticket_workspace_head_invalid', value: @ticket_workspace_head)) unless [true, false].include?(@ticket_workspace_head)
  end

  def ticket_workspace_head_ids_validation
    return if @ticket_workspace_head_ids.nil?

    errors.add(:can_see_all_tickets_from_associated_workspace_ids, message: CustomTranslate.by_strategy('contacts.ticket_workspace_head_ids.invalid_workspace_ids', value: @ticket_workspace_head_ids)) and return unless @ticket_workspace_head_ids.is_a?(Array) && @ticket_workspace_head_ids.all?(Integer)
    errors.add(:can_see_all_tickets_from_associated_workspace_ids, message: CustomTranslate.by_strategy('contacts.ticket_workspace_head_ids.multiple')) and return if @ticket_workspace_head_ids.size > 1
    # Validate if all items in @ticket_workspace_head_ids is present in @workspace_ids
    invalid_workspace_ids = (@ticket_workspace_head_ids - @workspace_ids)
    errors.add(:can_see_all_tickets_from_associated_workspace_ids, message: CustomTranslate.by_strategy('contacts.ticket_workspace_head_ids.invalid_workspace_ids', value: invalid_workspace_ids)) if invalid_workspace_ids.present?
  end

  def validate_active_requester
    errors.add(:department_ids, message: (Account.current.features_included?(:msp_plugin) ? :deactivated_user_msp : :deactivated_user), code: "operation_not_allowed") if @department_ids.present?
  end

  def add_dept_associated_error(error_msg_key)
    errors.add(:department_head, error_msg_key) if @department_head
    errors.add(:change_department_head, error_msg_key) if @dept_assoc_changes
  end

  def validate_reporting_manager_id
    return if Account.current.users.exists?(id: @reporting_manager_id)
    errors.add(:reporting_manager_id, :reporting_manager, reporting_manager: @reporting_manager_id)
  end

  def validate_reporting_manager_workspace_mapping
    return if @reporting_manager_id.blank?
    reporting_manager = Account.current.users.find_by(id: @reporting_manager_id)
    # Both contact and reporting manager can belong to multiple workspaces.
    # We check if they share at least one common workspace by intersecting the arrays using `&`.
    common_workspace_ids = @workspace_ids & reporting_manager&.member_workspaces&.pluck(:display_id).to_a
    errors.add(:reporting_manager_id, message: I18n.t('reporting_manager.reporting_manager_id.invalid_workspace')) if common_workspace_ids.empty?
  end

  def validate_location_id
    return if Account.current.cmdb_locations.exists?(id: @location_id)
    errors.add(:location_id, :location, location: @location_id)
  end

  def validate_location_workspace_mapping
    return if @location_id.blank?
    location = Account.current.cmdb_locations.find_by(id: @location_id)
    is_same_workspace = @workspace_ids.include?(location&.workspace_id)
    errors.add(:location_id, message: I18n.t('locations.location_id.invalid_workspace')) unless is_same_workspace
  end

  def validate_uniqueness_of_external_id
    return unless Account.current.all_users.exists?(external_id: @external_id)
    errors.add(:external_id, :duplicate_external_id, duplicate_external_id: @external_id)
  end

  def unassociated_emails
    @emails ||= @user_emails.select { |x| id != x.user_id }.map(&:email)
  end

  def view_dept_assoc_tkts_or_chngs
    #@user_id will only be populated for update. We do not need to check the db for create.
    #But even for update if department_ids is passed as empty, lets not check the db.
    depts = Account.current.department_users.where(user_id: @user_id) if @user_id && @department_ids.nil? 
    # (@user_id.nil? && @department_ids.blank?)  -- create use case
    # ( (!@user_id.nil?) && @department_ids.blank? && depts.blank?) -- update use case
    return unless (@user_id.nil? && @department_ids.blank?) || ( (!@user_id.nil?) && @department_ids.blank? && depts.blank?)
    error_msg_key = Account.current.features_included?(:msp_plugin) ? :view_all_tickets_msp : :view_all_tickets
    add_dept_associated_error(error_msg_key)
  end

  def get_required_attribute
    return if @skip_mandatory_fields_validation
    :required_for_agent
  end

  private

  def validate_primary_email
    if other_user_with_email_in_current_account(@primary_email, @item&.id)
      errors.add(:primary_email, :email_already_taken, invalid_emails: @primary_email)
    elsif email_already_taken_as_alias?(@primary_email, @is_update, @item&.email)
      errors.add(:primary_email, :alias_passed_instead_email, alias_emails: @primary_email)
    end
  end

  def validate_secondary_emails
    @secondary_emails.map(&:email).each do |user_eml|
      response = Freshid::V2::Models::User.find_by_alias(user_eml)
      if response && ((@is_update && response.id != @item&.freshid_user_id) || (!@is_update))
        if response.email == user_eml
          errors.add(:secondary_emails, :email_already_taken, invalid_emails: user_eml)
        else
          errors.add(:secondary_emails, :alias_passed_instead_email, alias_emails: user_eml)
        end
      end
    end
  end
end
