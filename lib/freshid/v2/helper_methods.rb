module Freshid::V2::HelperMethods
  # rubocop:disable  Metrics/AbcSize
  def update_user_fid_and_non_fid_attributes(user, user_params, attr_hash = User::FRESHID_USER_ATTRIBUTES_V2)
    is_login_alias_enabled = Account.current.login_with_alias?
    api_or_import_sec_emails = []
    api_or_import_sec_emails = @sec_emails if is_login_alias_enabled && @sec_emails
    # Update all fields locally first, then send FID fields to FID
    fid_params = user_params.slice(*attr_hash).dup
    # if user trying to update language as alpha, no need to update it to freshid because freshid is not supporting alpha as language.
    fid_params.delete(:language) if (user.language == Language::ALPHA_LANGUAGE && user_params[:language].present?) || user_params[:language] == Language::ALPHA_LANGUAGE
    if is_login_alias_enabled
      if (!user.agent?) && user_params.key?(:user_emails_attributes)
        user.check_and_create_alias_labels
        user_alias = filter_secondary_emails(user_params[:user_emails_attributes])
        fid_params[:u_emails] = user_alias
      else
        if (!user.agent) && api_or_import_sec_emails.present?
          api_or_import_sec_emails.map!(&:downcase).uniq!
          fid_params[:u_emails] = api_or_import_sec_emails
        end
      end
    end
    begin
      ActiveRecord::Base.transaction do
        if is_login_alias_enabled && (!user.agent) && (!user.email.nil?)
          validation = user.validate_aliases(fid_params[:u_emails], true, fid_params[:email])
          return false unless validation
          @old_sec_emails ||= user.secondary_emails.split(', ')&.map(&:downcase)
          @old_pri_email ||= user.email
          fid_params.merge!({old_sec_emails: @old_sec_emails, old_pri_email: @old_pri_email})
        end
        destroy_marked_emails(user) # added this to handle rails data conflict during swap
        # Update ALL fields locally
        return false unless user.update(user_params.except(:image_avatar_data, :user_emails_attributes, :preferences, :belongs_to_workspace_ids))
        persist_new_department_users(user) if user_params.key?(:department_users_attributes) # Added this to ensure saving of new department_users
        if fid_params.present?
          # Handle background jobs where User.current is nil (e.g., AD discovery via Probe)
          impersonation_info = prepare_impersonation_info if User.current.present? && !User.current.system_user?
          result = user.update_freshid_user(fid_params, impersonation_info)
          unless result
            user.errors.add(:base, I18n.t('activerecord.errors.messages.error_from_freshid')) if user.errors.empty?
            raise "Error while updating the FreshId user update response - #{result}"
          else
            update_avatar_data(user_params, user, result)
          end
        end
      end
    rescue Exception => e
      Rails.logger.error "Error while updating the user-> \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      user.errors.add(:base, I18n.t('activerecord.errors.messages.error_from_freshid')) if user.errors.empty?
      return false
    end
    true
  end
  # rubocop:enable  Metrics/AbcSize

  def filter_secondary_emails(email_attributes = {})
    sec_emails = []
    email_attributes.each do |_key, value|
      next if User::TRUE_POSSIBILITIES.include?(value[:primary_role]) || User::TRUE_POSSIBILITIES.include?(value[:_destroy]) || value[:email].empty?
      sec_emails << value[:email]
    end
    sec_emails.uniq!
    sec_emails
  end

  def validate_freshid_fields(user_params)
    freshid_params = user_params.slice(*User::FRESHID_USER_ATTRIBUTES_V2)
    freshid_params = freshid_params.to_h.with_indifferent_access if freshid_params.is_a?(ActionController::Parameters)
    freshid_params.store('custom_field', user_params['custom_field'])
    @user.assign_attributes(freshid_params)
    return false unless @user.valid?
    @user.reload
    true
  end

  def persist_new_department_users(user)
    user.department_users.select(&:new_record?).each(&:save!)
  end

  def update_avatar_data(non_freshid_attributes, user, result)
    return if result&.try(:id).blank?
    avatar_data = non_freshid_attributes[:image_avatar_data].split(',')[1] if non_freshid_attributes[:image_avatar_data]
    if avatar_data.present?
      user.update_profile_image_in_freshid(Account.current.organisation_domain, result.id, avatar_data)
    elsif non_freshid_attributes.dig(:avatar_attributes, :_destroy) == '1'
      user.delete_profile_image_in_freshid(Account.current.organisation_domain, result.id)
    end
  end

  def destroy_marked_emails(user)
    emails_to_destroy = user.user_emails.select(&:marked_for_destruction?).map(&:id)
    UserEmail.where(id: emails_to_destroy).destroy_all if emails_to_destroy.present?
  end

  def update_secondary_emails_to_freshid(user)
    if current_account.freshid_org_v2_enabled?
      user_params = build_freshid_user_params(user)
      user.update_freshid_user(user_params)
    end
    # TODO Below sleep to be cleaned up post fid refactoring
    sleep(BaseRedis.get_key(Redis::RedisKeys::SLEEP_FOR_FID_CALLBACK).to_i) if BaseRedis.key_exists?(Redis::RedisKeys::SLEEP_FOR_FID_CALLBACK)
    user.save
  end

  private

  def build_freshid_user_params(user)
    user_params = { email: user.primary_email.email, first_name: user.first_name, last_name: user.last_name, job_title: user.job_title,
      mobile: user.mobile, phone: user.phone, time_zone: user.time_zone, language: user.language }
    user_params.tap do |params|
      if current_account.login_with_alias?
        params[:u_emails] = user.secondary_user_emails.map(&:email)
        params[:verify_email] = true
      end
    end
  end

  def prepare_impersonation_info
    {
      user_id: User.current.freshid_user_id,
      account_id: Account.current.id.to_s
    }
  end
end
