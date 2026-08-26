class User
  module UserEmailCallbacks
    extend ActiveSupport::Concern
  included do
  
  #------User email callbacks starts here------------------------------
  #If the user is created by API call or agent create we need to create user_email
  before_validation :create_user_email, on: :create, :if => [:email_available?]

  #If email is updated for user through API or google or if the agent email is updated
  #user_email should be updated
  # before_validation :update_user_email, on: :update, :if => [:email_changed?]

  #To update the verified in user_email, when the active is changed
  after_update :update_verified, if: [:email_available?, :saved_change_to_active?]

  #For user email UI feature. To assign primary email. contact form with multiple emails.
  before_validation :assign_primary_email, on: :create

  #To update user table's email on user create through contact form with multiple emails
  before_validation :update_user_table_email, on: :create, :unless => [:email_available?]

  #To update the primary email on user's update through contact form with multiple emails
  before_validation :set_primary_email, on: :update, :unless => [:email_changed?]

  validate :check_email_configs, unless: -> { ::Account.current&.new_signup? }

  #------User email callbacks ends here------------------------------

  before_update :make_inactive, :if => :email_changed?
  after_update :drop_authorization , if: :saved_change_to_email?
  end

  def drop_authorization
    return if email.present? && account.freshid_org_v2_enabled?
    authorizations.each do |auth|
      auth.destroy
    end
  end

  # rubocop:disable Cop/CopDisableFinder
  # rubocop:disable Metrics/PerceivedComplexity
  def update_user_email
    # for user email
    if primary_email
      if email_available?
        # if setting secondary email as primary email
        changed_to_primary = user_emails.find() { |user_email| user_email.email == email }
        if changed_to_primary.present? && changed_to_primary.primary_role == false
          changed_to_primary.reload
          changed_to_primary.primary_role = true
          primary_email.mark_for_destruction
        else
          primary_email.email = self[:email]
          user_emails.detect(&:primary_role?).email = self[:email]
          primary_email.verified = false
          true
        end
      else
        primary_email.mark_for_destruction
      end
    else
      build_primary_email({email: self[:email], primary_role: true, verified: active, account_id: account.id}) if email_available?
    end
  end
  # rubocop:enable Metrics/PerceivedComplexity
  # rubocop:enable Cop/CopDisableFinder

  def remove_duplicate_emails
    email_array = []
    user_emails.reject(&:marked_for_destruction?).each do |ue|
      ue.mark_for_destruction if email_array.include?(ue.email) && ue.new_record?
      email_array << ue.email
    end
  end

  def set_primary_email
    return if allow_save # skipping this to avoid duplicate calls via service object
    if self.user_emails.present?
      available_emails = self.user_emails.reject(&:marked_for_destruction?)
      if available_emails.present?
        current_primary = available_emails.detect(&:primary_role?) || available_emails.first
        if primary_email
          reset_primary_email(current_primary.id) if current_primary.email != primary_email.email && current_primary.id != primary_email.id
        else
          current_primary.primary_role = true
          self.primary_email = current_primary #uncommenting it as while assigning email to a phone contact, the primary email was not bound to the user
        end
        self.email = current_primary.email
      else
        self.primary_email = nil
        self.email = nil
      end
    end
  end

  private

  def make_inactive
    self.active = self.primary_email.verified? if self.primary_email
    true
  end

  def assign_primary_email
    if primary_email.blank? and self.user_emails.present?
      self.user_emails.first.primary_role = true if self.user_emails.select(&:primary_role?).empty?
      self.primary_email = self.user_emails.select(&:primary_role?).first
    end
  end

  def check_email_configs
    return unless account.persisted?
    reply_emails = account.all_email_configs.pluck("LOWER(reply_email)")

    available_emails = user_emails.map { |user_email| user_email.email.downcase unless user_email.marked_for_destruction? }
    if (available_emails & reply_emails).present? || reply_emails.include?(self.email)
      self.errors.add(:email, I18n.t('users.invalid_email_reply_email'))
    end
  end

  def create_user_email
    # for user email
    build_primary_email({email: self[:email], primary_role: true, verified: active}) if user_emails.empty?
  end

  def update_verified
    UserEmail.where(user_id: self.id).update_all(verified: self.active)
  end

  def update_user_table_email
    self[:email] = ((primary_email.present? and !primary_email.marked_for_destruction?) ? primary_email.email.downcase : nil)
  end

  def user_email_absent?
    (self.primary_email.blank? or primary_changed.present?)
  end

  def primary_changed #will happen only with contact_merge_ui
    self.user_emails.select{|x| (x.email_changed? or x.marked_for_destruction?) and x.primary_role?}
  end

  def email_available?
    self[:email].present?
  end

    #feature checks        #feature checks
    def user_emails_migrated?    
      # for user email delta   
      self.account.user_emails_migrated?   
    end
  end
end