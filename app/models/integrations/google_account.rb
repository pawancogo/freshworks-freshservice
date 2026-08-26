# encoding: utf-8
# WARNING!!!  This class is little raw.  It do not disable any notifications, do not handle paging completely or do not have import, export and sync time knowledge.  
# Check out google_contacts_importer for proper import, export or merge functionalities.

class Integrations::GoogleAccount < ApplicationRecord
  self.primary_key = :id
  include Integrations::GoogleContactsUtil
  include Integrations::OauthHelper
  include Integrations::Constants

  belongs_to :account
  belongs_to :installed_application
  belongs_to :sync_tag, :class_name => "Helpdesk::Tag"
  serialize :last_sync_status, Hash
  has_many :google_contacts, :dependent => :delete_all
  has_many :config_items, :class_name => 'Cmdb::ConfigItem', :as => :author
  attr_accessor :import_groups, :access_token # Non persisted property used only for importing.

  #In OAuth2 , google_account.token = oauth2.access_token, google_account.secret = oauth2.refresh_token.
  def self.find_or_create(params, account)
    id = params[:id]
    id = params[:integrations_google_account][:id] if id.blank?
    sync_tag_name = params[:integrations_google_account][:sync_tag]
    if id.blank?
      # The below line has to be removed, to support multiple sync for same google account.
      goog_acc = Integrations::GoogleAccount.where(email: params[:integrations_google_account][:email], account_id: account).first unless params[:integrations_google_account][:email].blank?
    else
      goog_acc = Integrations::GoogleAccount.where(id: id, account_id: account).first
    end
    filtered_google_account_params = params[:integrations_google_account].except(:id, :sync_tag, :account, :installed_application_id)
    if goog_acc.blank?
      goog_acc = Integrations::GoogleAccount.new(filtered_google_account_params)
    else
      goog_acc.attributes = filtered_google_account_params
    end
    installed_application_id = params[:integrations_google_account][:installed_application_id]
    goog_acc.installed_application_id = installed_application_id if installed_application_id.present?
    goog_acc.account = account
    goog_acc.sync_tag = sync_tag_name.blank? ? nil : account.tags.find_or_create_by(name: sync_tag_name)
    goog_acc
  end

  def self.account_exist?(account, app_name, email)
    google_accounts = Integrations::GoogleAccount.find_all_installed_google_accounts(account, app_name)
    google_accounts.each { |google_account| return true if google_account.email == email }
    false
  end

  def self.find_all_installed_google_accounts(account=nil, app_name="google_contacts")
    selected_app = Integrations::Application.where(name: app_name).first
    conditions = ["installed_applications.application_id = ?", selected_app]
    unless account.blank?
      conditions = ["installed_applications.application_id = ? and installed_applications.account_id = ?  and google_accounts.installed_application_id = installed_applications.id", selected_app, account]
    end
    Integrations::GoogleAccount.where(conditions).select("google_accounts.*, installed_applications.configs")
      .joins("INNER JOIN installed_applications ON installed_applications.account_id=google_accounts.account_id").all
  end

  def create_google_group(group_name, use_oauth2 = nil)
    access_token = prepare_access_token(token, secret, use_oauth2)
    contact_group_id = Google::PeopleApi::Client.new(self, access_token.token).create_contact_group(group_name)
    contact_group_id
  end

  def fetch_all_google_groups(use_oauth2 = nil)
    google_account = self 
    token = google_account.token
    secret = google_account.secret
    access_token = prepare_access_token(token, secret, use_oauth2)
    parsed_all_contact_groups = Google::PeopleApi::Client.new(google_account, access_token.token).fetch_all_contact_groups
    google_groups_arr = []
    return google_groups_arr if parsed_all_contact_groups.nil?
    parsed_all_contact_groups['contactGroups'].each do |contact_group|
      google_group = Integrations::GoogleGroup.new
      google_group.group_id = contact_group['resourceName']
      google_group.name = contact_group['name']
      google_groups_arr.push(google_group)
    end
    google_groups_arr
  end

  # If group_id is null or empty then the group_id configured to sync will be used.  Use 'none' as group_id to fetch complete contact list.
  # group_id will be ignored in case 'import_groups' has any groups to import.
  # This method uses paging. If the number of contacts returned is more than max_results (By default 1000), it is calling method's 
  #      responsibility to call this method again to fetch the next page.
  #      If 'import_groups' is used then the imported group will be removed.  In that case it is calling methods 
  #      responsibility to call this method again until the 'import_groups' is empty.
  def fetch_latest_google_contacts(group_ids, sync_type)
    query_params = {
      contact_fields: GOOGLE_API_CONTACT_FIELDS,
      sync_type: sync_type,
      group_ids: group_ids
    }
    query_params[:sync_token] = sync_token if sync_type.eql?(SyncType::SYNC_CONTACTS)
    fetch_google_contacts(query_params)
  end

  def update_google_contacts(db_contacts, sync_type, batch = false)
    contact_objects = fetch_contact_objects(db_contacts, sync_type)
    create_contact_objects = contact_objects[:create_contact_objects]
    update_contact_objects = contact_objects[:update_contact_objects]
    delete_contact_objects = contact_objects[:delete_contact_objects]
    begin
      add_stats = create_contact_objects.length.positive? ? add_google_contact(create_contact_objects, batch) : [0, 0]
      upd_stats = update_contact_objects.length.positive? ? update_google_contact(update_contact_objects, batch) : [0, 0]
      del_stats = delete_contact_objects.length.positive? ? delete_google_contact(delete_contact_objects, batch) : [0, 0]
    rescue StandardError => e
      Rails.logger.error "Problem in exporting google contact #{db_contact.email}. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
    end
    fetch_update_stats(add_stats, upd_stats, del_stats)
  end

  def fetch_google_contacts(query_params)
    access_token = prepare_access_token(token, secret)
    people_api_service_obj = IntegrationServices::Services::Google::PeopleApiService.new(self, access_token.token)
    person_response_object = people_api_service_obj.fetch_contact_group_person_objects(query_params)
    return person_response_object if query_params[:sync_type].eql?(SyncType::IMPORT_EXPORT)
    google_users = convert_to_user_objects(person_response_object)
    Rails.logger.info "#{google_users.length} users from google account has been fetched with query #{query_params.inspect}. Email: #{email},  #{google_users.inspect}"
    google_users
  end

  def convert_to_user_objects(google_contacts)
    google_users = []
    google_contacts.each do |google_contact|
      converted_user = convert_to_user(google_contact)
      google_users.push(converted_user) unless converted_user.nil?
    end
    google_users
  end

  def convert_to_google_objects(db_contacts)
    google_objects = []
    db_contacts.each do |db_contact|
      google_object = initialize_google_attrs(db_contact)
      google_objects << google_object
    end
    google_objects
  end

  def delete_google_contact(db_contacts, batch = false)
    stats = [0, 0]
    return stats if db_contacts.blank?
    access_token = prepare_access_token(token, secret)
    return perform_batch_delete_google_contacts(db_contacts, access_token) if batch
    perform_delete_google_contacts(db_contacts, access_token)
    stats
  end

  private

    def fetch_update_stats(add_stats, upd_stats, del_stats)
      # 1st array represents successful stats, 2nd one represents error stats
      # within each array -> 0: add, 1: update, 2: delete
      stats = [[0, 0, 0], [0, 0, 0]]
      stats.each_index do |i|
        stats[i].each_index do |j|
          stats[i][j] += add_stats[i] if j.zero?
          stats[i][j] += upd_stats[i] if j == 1
          stats[i][j] += del_stats[i] if j == 2
        end
      end
      stats
    end

    def fetch_contact_objects(db_contacts, sync_type)
      create_contact_objects = []
      update_contact_objects = []
      delete_contact_objects = []
      db_contacts.each do |db_contact|
        if db_contact.deleted && overwrite_existing_user
          delete_contact_objects << db_contact
        elsif sync_type == SyncType::IMPORT_EXPORT || db_contact.google_contacts.length.zero?
          create_contact_objects << db_contact
        elsif overwrite_existing_user
          update_contact_objects << db_contact
        end
      end
      { create_contact_objects: create_contact_objects, update_contact_objects: update_contact_objects, delete_contact_objects: delete_contact_objects }
    end

    def handle_update_batch_response(db_contacts, response, action)
      successful_count = 0
      error_count = response['contactErrors'].present? ? response['contactErrors'].keys.size : 0
      errored_contact_indexes = response['contactErrors'].keys.map(&:to_i) if error_count.positive?
      if action.eql?(CREATE)
        successful_count = response['createdPeople'].size
        handle_response_create_action(db_contacts, response, errored_contact_indexes)
      elsif action.eql?(UPDATE)
        successful_count = response['updateResult'].keys.size
        handle_response_update_action(db_contacts, response, errored_contact_indexes)
      end
      [successful_count, error_count]
    end

    def handle_response_create_action(db_contacts, response, errored_contact_indexes)
      index = 0
      response['createdPeople'].each do |created_people|
        index += 1 if errored_contact_indexes.present? && errored_contact_indexes.include?(index)
        contact_resource_name = created_people['requestedResourceName']
        contact_etag = created_people['person']['etag']
        if db_contacts[index].google_contacts.blank?
          update_google_contact_id(db_contacts[index], google_id: contact_resource_name, etag: contact_etag)
        else
          db_contacts[index].google_contacts.first['google_id'] = contact_resource_name
        end
        index += 1
      end
    end

    def handle_response_update_action(db_contacts, response, errored_contact_indexes)
      index = 0
      response['updateResult'].keys.each do |updated_people|
        index += 1 if errored_contact_indexes.present? && errored_contact_indexes.include?(index)
        contact_resource_name = updated_people
        contact_etag = response['updateResult'][updated_people]['person']['etag']
        update_google_contact_id(db_contacts[index], google_id: contact_resource_name, etag: contact_etag)
        index += 1
      end
      return if errored_contact_indexes.blank?
      response['contactErrors'].each do |contact_error|
        next unless contact_error[index]['code'] == 404

        contact_resource_name = db_contacts[index].google_contacts.first.google_id
        db_contact = find_user_by_google_id(contact_resource_name)
        add_google_contact([db_contact])
        Rails.logger.info "Contact does not exist. Adding the contact #{db_contact} with google id #{contact_resource_name}"
      end
    end

    def add_google_contact(contacts, batch = false)
      stats = [0, 0]
      google_account = self
      access_token = prepare_access_token(google_account.token, google_account.secret)
      if batch
        google_contact_object = convert_to_google_objects(contacts)
        contacts_create_response = Google::PeopleApi::Client.new(google_account, access_token.token).batch_create_contact(google_contact_object)
        if contacts_create_response.present?
          stats = handle_update_batch_response(contacts, contacts_create_response, CREATE)
        else
          stats[1] += contacts.length
        end
      else
        contacts.each do |db_contact|
          google_contact_object = convert_to_google_objects([db_contact]).first
          person_response = Google::PeopleApi::Client.new(google_account, access_token.token).create_contact(google_contact_object)
          next if person_response.blank?

          contact_resource_id = person_response['resourceName']
          contact_etag = person_response['etag']
          updated = update_google_contact_id(db_contact, google_id: contact_resource_id, etag: contact_etag)
          Rails.logger.info "Newly added contacts id #{contact_resource_id}, updated #{updated}"
        end
      end
      stats
    end

    def update_google_contact(db_contacts, batch = false)
      stats = [0, 0]
      google_account = self
      access_token = prepare_access_token(google_account.token, google_account.secret)
      if batch
        # Perform batch update of google contacts
        google_contact_objects = convert_to_google_objects_for_batch_update(db_contacts)
        person_response = Google::PeopleApi::Client.new(google_account, access_token.token).batch_update_contact(google_contact_objects)
        if person_response.present?
          stats = handle_update_batch_response(db_contacts, person_response, UPDATE)
        else
          stats[1] += db_contacts.length
        end
      else
        # Loop over each contact and perform update
        db_contacts.each do |db_contact|
          google_contact_object = convert_to_google_objects([db_contact]).first
          contact_resource_name = db_contact.google_contacts.first.google_id
          google_contact_object['etag'] = db_contact.google_contacts.first.etag
          person_response = Google::PeopleApi::Client.new(google_account, access_token.token).update_contact(contact_resource_name, google_contact_object)
          next if person_response.blank?

          contact_resource_id = person_response['resourceName']
          contact_etag = person_response['etag']
          updated = update_google_contact_id(db_contact, google_id: contact_resource_id, etag: contact_etag)
          Rails.logger.debug "Updated/added contact #{db_contact}, response: #{updated.inspect}"
        end
      end
      stats
    end

  def perform_batch_delete_google_contacts(db_contacts, access_token)
    stats = [0, 0]
    contact_resource_ids = fetch_db_contact_resource_names(db_contacts)
    client_response = Google::PeopleApi::Client.new(self, access_token.token).batch_delete_contact(contact_resource_ids)
    if client_response
      db_contacts.each do |db_contact|
        destroy_google_contact(db_contact, id)
        stats[0] += 1
      end
    else
      Rails.logger.info "Error occurred in batch delete of contacts : #{client_response.inspect}"
      stats[1] += db_contacts.length
    end
    stats
  end

  def perform_delete_google_contacts(db_contacts, access_token)
    db_contacts.each do |db_contact|
      Rails.logger.debug "Deleting contact #{db_contact.email} in google for account #{db_contact.account_id}."
      contact_resource_id = db_contact.google_contacts.first.google_id if db_contact.google_contacts.present?
      Rails.logger.info "No google contact present for user #{db_contact.inspect}" if db_contact.google_contacts.blank?
      perform_delete_google_contact(access_token, contact_resource_id, db_contact)
    end
  end

  def perform_delete_google_contact(access_token, contact_resource_id, db_contact)
    Rails.logger.info "Google contact not present : #{db_contact.inspect}" and return if contact_resource_id.nil?
    client_response = Google::PeopleApi::Client.new(self, access_token.token).delete_contact(contact_resource_id)
    if client_response
      Rails.logger.info "Deleted contact: #{db_contact}, response #{client_response.inspect}"
      destroy_google_contact(db_contact, id)
    else
      Rails.logger.info "Error in deleting contact : #{db_contact.inspect}"
    end
  end

  def convert_to_google_objects_for_batch_update(db_contacts)
    resource_object = {}
    db_contacts.each do |db_contact|
      google_object = initialize_google_attrs(db_contact)
      resource_name = db_contact.google_contacts.first.google_id
      resource_object[resource_name] = google_object
    end
    resource_object
  end

  def create_or_update_departments(org_list, user, department_ids)
    delete_department_ids = department_ids
    org_list.each do |org_name|
      org_name.strip!
      department = account.departments.find_by(name: org_name) if department.blank?
      if department.blank?
        create_new_department(user, org_name)
      else
        user.department_users.build(department_id: department.id) if department_ids.blank? || !department_ids.include?(department.id)
        delete_department_ids.delete(department.id) if user.id.present?
      end
    end
    delete_department_ids
  end

  def create_new_department(user, org_name)
    department = user.departments.build(name: org_name, account_id: account.id)
    department.save
    user.department_users.create(department_id: department.id) unless user.new_record?
  end

  def load_or_build_departments(org_name, user)
    if org_name.blank?
      return user if user.id.blank?
      delete_departments_associated_for_a_user(get_departments_for_a_user(user), user)
      return user
    end
    org_list = org_name.split(/,/)
    department_ids = user.department_users.pluck(:department_id) if user.id.present?
    delete_department_ids = create_or_update_departments(org_list, user, department_ids)
    return user if user.persisted?
    delete_departments_associated_for_a_user(delete_department_ids, user)
    user
  end

  def delete_departments_associated_for_a_user(department_ids, user)
    department_ids.each do |dept_id|
      user.department_users.find_by(department_id: dept_id).destroy
    end
  end

  def get_departments_for_a_user(user)
    user.department_users.pluck(:department_id)
  end

  def convert_to_user(google_contact_object)
    goog_contact_detail = parse_google_contact_object(google_contact_object)
    user = fetch_db_user(goog_contact_detail)
    # if user is an agent return
    return if user.nil?
    load_or_build_google_contact(goog_contact_detail, user)
    user.add_tag sync_tag # Tag the user with the sync_tag
    # Set the values for the user.
    goog_contact_detail.each do |key, value|
      next unless USER_FIELDS.include?(key)
      if value.blank?
        user.send("#{key}=", value) if user.id.present?
        next
      end
      user.send("#{key}=", value)
    end
    user.account = account if user.account.blank?
    user.language = account.language if user.new_record?

    # organizations name will be considered as department
    user = load_or_build_departments(goog_contact_detail[:org_name], user)
    user
  end

  def update_google_contact_id(db_contact, contact_attributes)
    return false if db_contact.blank?
    g_cnt = fetch_current_account_contact(db_contact)
    if g_cnt
      return false if g_cnt.google_id == contact_attributes[:google_id]
    else
      db_contact.google_contacts.build(google_account: self)
      g_cnt = db_contact.google_contacts[0]
    end
    contact_attributes.each { |key, value| g_cnt.safe_send(:write_attribute, key, value) if value.present? }
    db_contact.save!
  end

  def fetch_db_user(goog_contact_detail)
    user = nil
    # Get the user based on his primary email address
    user = find_user_by_email(goog_contact_detail[:email]) if goog_contact_detail[:email].present?
    # user is not found using email then fetch user based on his google id. mostly used for deleted users in google contacts.
    user = find_user_by_google_id(goog_contact_detail[:google_id]) if user.blank?

    return nil if user && user.agent?

    # Create the user if not able to fetch with any of the above options
    user = User.new(account: account) if user.blank?
    user
  end

  def load_or_build_google_contact(goog_contact_detail, user)
    gcnt = fetch_current_account_contact(user)
    if gcnt.blank?
      user.google_contacts.build(google_account: self) # Will not persist the data in DB even if new_record? is true.
      gcnt = user.google_contacts[0]
    end
    gcnt.google_id = goog_contact_detail[:google_id]
    gcnt.etag = goog_contact_detail[:etag]
  end

  def find_user_by_email(email)
    account.user_emails.user_for_email(email) if email.present?
  end

  def find_user_by_google_id(google_id)
    account.all_users.includes(:tags).where(['google_contacts.google_id = ? and google_contacts.google_account_id = ?', google_id, id])
      .joins('INNER JOIN google_contacts ON google_contacts.user_id=users.id').first if google_id.present?
  end

  def fetch_current_account_contact(db_contact) # possible dead code
    db_contact.google_contacts.each do |g_cnt|
      return g_cnt if g_cnt.google_account_id == id
    end
    return nil
  end

  # Has custom logic to migrate to OAuth2 if it is enabled using OAuth1.
  def prepare_access_token(token, secret, use_oauth2 = nil)
    access_token_object = get_oauth2_access_token(GOOGLE_CONTACTS['provider'], secret, GOOGLE_CONTACTS['app_name'])
    access_token_object
  end

  CREATE = 'create'
  RETRIEVE = 'retrieve'
  UPDATE = 'update'
  DELETE = 'delete'
end
