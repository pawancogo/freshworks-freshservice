module Integrations::GoogleContactsUtil
  include Integrations::Constants

  NilClass.class_eval do
    # define each method in the Nil class.  So that no need to check the blank every time before iterating.
    def each
      # do nothing. will not iterate the loop.
    end

    def length
      0
    end

    def end_with?(str)
      false
    end

    # below does nothing. will return nil. but do not throw error.
    def value
    end

    def attribute
    end

    def google_contacts
    end
    def google_id
    end
=begin
    def method_missing(meth_name, *args, &block)
      meth_name = meth_name.to_s
      matched = /(.*)_\?/.match(meth_name)
      if matched.blank?
        raise NoMethodError, "undefined method `#{meth_name}' for #{self.to_s}"
      else
        return nil
      end
    end
=end
  end

  def destroy_google_contact(db_contact, google_account_id)
    google_contact = GoogleContact.where(['user_id = ? AND google_account_id = ?', db_contact.id, google_account_id]).first
    google_contact.destroy unless google_contact.nil?
  end

  # Called during Google to Freshdesk case.
  # JSON to Google Contact object conversion.
  def parse_google_contact_object(contact_object)
    goog_contact_detail = {}
    goog_contact_detail[:google_id] = contact_object['resourceName']
    goog_contact_detail[:etag] = contact_object['etag']
    goog_contact_detail[:deleted] = contact_object['metadata']['deleted'].to_s.to_bool if contact_object['metadata'].present?
    return goog_contact_detail if goog_contact_detail[:deleted]

    goog_contact_detail[:google_contact_json] = contact_object
    goog_contact_detail = extract_email_addresses(contact_object, goog_contact_detail)
    goog_contact_detail[:name] = contact_object['names'][0]['displayName']
    goog_contact_detail = extract_addresses(contact_object, goog_contact_detail)
    goog_contact_detail = extract_phone_numbers(contact_object, goog_contact_detail)
    goog_contact_detail = extract_organisations(contact_object, goog_contact_detail)
    goog_contact_detail = extract_biographies(contact_object, goog_contact_detail)
    goog_contact_detail[:google_group_ids] = sync_group_id
    goog_contact_detail
  end

  def extract_email_addresses(contact_object, goog_contact_detail)
    goog_contact_detail[:second_email] = nil
    contact_object['emailAddresses'].each do |email_object|
      is_primary = email_object['metadata']['primary']
      email = email_object['value']
      if is_primary.present? && is_primary
        goog_contact_detail[:email] = email
      else
        goog_contact_detail[:second_email] = email
        goog_contact_detail[:email] = email if goog_contact_detail[:email].blank?
      end
    end
    goog_contact_detail[:second_email] = nil if goog_contact_detail[:second_email] == goog_contact_detail[:email]
    goog_contact_detail
  end

  def extract_addresses(contact_object, goog_contact_detail)
    goog_contact_detail[:address] = nil
    contact_object['addresses'].each do |address|
      goog_contact_detail[:address] = address['formattedValue'] if address['type'] == 'work'
    end
    goog_contact_detail
  end

  def extract_phone_numbers(contact_object, goog_contact_detail)
    goog_contact_detail[:phone] = nil
    goog_contact_detail[:mobile] = nil
    contact_object['phoneNumbers'].each do |phone_number|
      value = phone_number['value']
      if phone_number['type'] == 'work'
        goog_contact_detail[:phone] = value
      elsif phone_number['type'] == 'mobile'
        goog_contact_detail[:mobile] = value
      elsif goog_contact_detail[:phone].blank?
        goog_contact_detail[:phone] = value
      elsif goog_contact_detail[:mobile].blank?
        goog_contact_detail[:mobile] = value
      end
    end
    goog_contact_detail
  end

  def extract_organisations(contact_object, goog_contact_detail)
    goog_contact_detail[:org_name] = nil
    goog_contact_detail[:job_title] = nil
    contact_object['organizations'].each do |org|
      goog_contact_detail[:org_name] = org['name'] if org['name'].present?
      goog_contact_detail[:job_title] = org['title'] if org['title'].present?
    end
    goog_contact_detail
  end

  def extract_biographies(contact_object, goog_contact_detail)
    goog_contact_detail[:description] = contact_object['biographies'].present? ? contact_object['biographies'][0]['value'] : nil
    goog_contact_detail
  end

  def enable_integration(goog_acc)
    config_hash = construct_installed_app_config(goog_acc)
    Integrations::Application.install_or_update(APP_NAMES[:google_contacts], goog_acc.account, config_hash)
    goog_acc.save!
  end

  def remove_installed_app_config(google_acc_id)
    current_config = nil
    google_acc = current_account.google_accounts.find_by(id: google_acc_id)
    installed_app = current_account.installed_applications.with_name("google_contacts").first
    current_config = installed_app["configs"][:inputs] unless installed_app["configs"].blank?
    unless current_config.blank? || current_config["OAuth2"].blank?
      if current_config["OAuth2"].include?("#{google_acc.email}") #Redundant check, remove it in the next iteration.
        current_config["OAuth2"].delete("#{google_acc.email}") 
        installed_app.save
      end
    end
  end

  def fetch_db_contact_resource_names(db_contacts)
    contact_resource_names = []
    db_contacts.each do |db_contact|
      contact_resource_names << db_contact.google_contacts.first.google_id
    end
    contact_resource_names
  end

  def construct_name_object(display_name)
    return nil if display_name.blank?
    [
      {
        'givenName': display_name,
        'displayNameLastFirst': display_name
      }
    ]
  end

  def construct_email_object(email, type = 'primary')
    return nil if email.blank?

    payload = {
      'type': (type == 'primary') ? 'work' : 'home',
      'value': email
    }
    payload['metadata'] = { 'sourcePrimary': true } if type == 'primary'
    payload
  end

  def construct_mobile_number_request(mobile_number, type)
    request = {
      'value': mobile_number,
      'type': type
    }
    request.merge!('metadata': { 'sourcePrimary': true }) if type == 'work'
    request
  end

  def construct_address_object(address)
    return nil if address.blank?
    [
      {
        'metadata': {
          'sourcePrimary': true
        },
        'type': 'work',
        'formattedValue': address
      }
    ]
  end

  def construct_description_object(description)
    return nil if description.blank?
    {
      'value': description
    }
  end

  def construct_contact_group_membership_object(sync_group_id)
    {
      'contactGroupMembership': {
        'contactGroupResourceName': sync_group_id
      }
    }
  end

  def construct_organizations_object(db_contact)
    company_names = db_contact.departments.pluck(:name).join(',')
    job_title = db_contact.job_title
    return nil if company_names.blank? && job_title.blank?
    [
      {
        'metadata': {
          'sourcePrimary': true
        },
        name: company_names,
        title: job_title
      }
    ]
  end

  def initialize_google_attrs(db_contact)
    google_object = {}
    google_object['names'] = construct_name_object(db_contact.name)
    google_object['emailAddresses'] = []
    google_object['emailAddresses'] << construct_email_object(db_contact.email)
    google_object['emailAddresses'] << construct_email_object(db_contact.second_email, 'secondary')
    google_object['phoneNumbers'] = []
    google_object['phoneNumbers'] << construct_mobile_number_request(db_contact.mobile, 'mobile') if db_contact.mobile.present?
    google_object['phoneNumbers'] << construct_mobile_number_request(db_contact.phone, 'work') if db_contact.phone.present?
    google_object['addresses'] = construct_address_object(db_contact.address)
    google_object['biographies'] = construct_description_object(db_contact.description)
    google_object['memberships'] = []
    google_object['memberships'] << construct_contact_group_membership_object(sync_group_id) if sync_group_id.present?
    google_object['organizations'] = []
    google_object['organizations'] << construct_organizations_object(db_contact)
    google_object
  end

  def send_success_email(status, options = {})
    options = HashWithIndifferentAccess.new(options)
    return unless options[:send_email]
    email_params = { email: options[:email], domain: options[:domain], status: status }
    Rails.logger.info "Sending google import mail with params #{email_params.inspect}"
    Admin::DataImportMailer.google_contacts_import_email(email_params).deliver_custom
  end

  def send_error_email(status, options = {}) # possible dead code since this scenario will not happen
    options = HashWithIndifferentAccess.new(options)
    return unless options[:send_email]
    email_params = { email: options[:email], domain: options[:domain], status: status }
    Admin::DataImportMailer.google_contacts_import_error_email(email_params).deliver_custom
  end

  private

  def construct_installed_app_config(goog_acc)
    installed_app = goog_acc.account.installed_applications.with_name('google_contacts').first
    current_config = nil # Can do a compact & flatten and can make the initial assignment as {}
    current_config = installed_app['configs'][:inputs] if installed_app['configs'].present?
    unless current_config.blank? || current_config['OAuth2'].blank?
      current_config['OAuth2'] << "#{goog_acc.email}"
    else
      current_config = {}
      current_config['OAuth2'] = ["#{goog_acc.email}"]
    end
    current_config
  end

  USER_FIELDS = [:name, :deleted, :description, :email, :second_email, :mobile, :phone, :address, :job_title, :updated_at]
end
