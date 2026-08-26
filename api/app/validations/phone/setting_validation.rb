class Phone::SettingValidation < ApiValidation
  attr_accessor :domain, :email, :password

  validates :domain, data_type: { rules: String, required: true },
            custom_format: { with: ApiConstants::FRESH_CALLER_DOMAIN_REGEX, multiline: false, accepted: :'valid domain' }, if: :is_link_account
  validates :email, data_type: { rules: String, required: true },
             custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address' }, if: :is_link_account
  validates :password, data_type: { rules: String, required: true }, if: :is_link_account
  validate :validate_integration
  validate :check_users, if: -> {(add_member? && check_account) || remove_member?}
  private

  def validate_integration
    if PhoneConstants::INTEGRATION_ACTIONS.include?(@action.to_sym)
      errors.add(:freshcaller, :already_linked) if fc_integrated?
    else
      errors.add(:freshcaller, :fc_not_linked) unless fc_integrated?
    end
  end

  def check_users
    freshcaller_delegator = SettingDelegator.new(user_id: @user_id)
    if freshcaller_delegator.valid?
      errors.add(:freshcaller, :user_exists) if @item.user_credentials.find_by(id: @user_id).present?
    else
      errors.add(:freshcaller, :user_invalid)
    end
  end

  def fc_integrated?
    Account.current.installed_app_data(Integrations::Constants::HIDDEN_APPS[:freshcaller]).present?
  end

  def is_link_account
    @action.to_sym == :link_account
  end

  def add_member?
    @action.to_sym == :add_member
  end

  def remove_member?
    @action.to_sym == :remove_member
  end

  def check_account
    @item.present? ? true : (errors[:freshcaller] << :account_deleted and false)
  end

end
