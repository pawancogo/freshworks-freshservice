require 'xmlsimple'

class Integrations::GoogleContactsImporter
  include Integrations::GoogleContactsUtil
  include Helpdesk::ToggleEmailNotification

  def initialize(google_account = nil)
    @google_account = google_account
  end

  def self.sync_google_contacts_for_all_accounts
    # The below query fetches GoogleAccount along with InstalledApplication's configs field through inner join.  So only if the google_contacts integration is enabled this will fetch the detail.
    google_accounts = Integrations::GoogleAccount.current_pod.find_all_installed_google_accounts
    google_accounts.each do |google_account|
      # sync_type = YAML::load(google_account.configs)[:inputs]["sync_type"]
      Account.reset_current_account
      begin
        if google_account.account.blank? or !google_account.account.active?
          # Rails.logger.info "Account #{google_account.account.name} expired.  Google contacts syncing disabled."
        else
          goog_cnt_importer = Integrations::GoogleContactsImporter.new(google_account)
          # if Time.now > google_account.last_sync_time+86400 # Start the syncing only if the last sync time more than an hour.
          goog_cnt_importer.sync_google_contacts
          # end
        end
      rescue => err
        Rails.logger.error "Error while syncing google_contacts for account #{google_account.inspect}. \n#{err.message}\n#{err.backtrace.join("\n\t")}"
      end
    end
  end

  def import_google_contacts(options = {})
    options[:sync_type] = SyncType::IMPORT_EXPORT
    sync_google_contacts options
  end

  def sync_google_contacts(options = {})
    @google_account.account.make_current
    sync_type = options[:sync_type].presence || SyncType::SYNC_CONTACTS
    sync_stats = { status: :error} # If no exception occurs then the status will be reset with proper status else it will say in error status.
    begin
      update_last_sync_status
      return import_or_sync_contacts(sync_type, options)
    rescue => e
      save_sync_stats(sync_stats, sync_type)
      NewRelic::Agent.notice_error(e, { google_account_id: @google_account.id, sync_type: sync_type})
      send_error_email(@google_account.last_sync_status, options)
    end
    return @google_account
  end

  private

  def update_last_sync_status
    # Do not proceed further if the status is still in 'progress'.
    @google_account.last_sync_status = {} if @google_account.last_sync_status.blank?
    raise 'Syncing still in progress.' if @google_account.last_sync_status[:status] == :progress
    # Check and Store the 'progress' status.
    @google_account.last_sync_status[:status] = :progress
    @google_account.save! unless @google_account.new_record?
    # Disable notification before doing any other operations.
    disable_notification(@google_account.account)
  end

  def import_or_sync_contacts(sync_type, options)
    overwrite_existing_user = options[:overwrite_existing_user].presence || @google_account.overwrite_existing_user
    group_ids = options[:group_ids].presence || Array(@google_account.sync_group_id)
    case sync_type
    when SyncType::IMPORT_EXPORT
      stats = sync_contacts_import_export(overwrite_existing_user, group_ids, options)
      @google_account.last_sync_status[:db_stats] = stats[:db_stats]
      @google_account.last_sync_status[:google_stats] = stats[:google_stats]
      @google_account.save! unless @google_account.new_record?
    when SyncType::SYNC_CONTACTS
      return sync_contacts(group_ids, overwrite_existing_user, options)
    end
  end

  def sync_contacts(group_ids, overwrite_existing_user, options)
    stats = sync_contacts_periodic_sync(overwrite_existing_user, group_ids)
    sync_stats = { status: :success, db_stats: stats[:db_stats], google_stats: stats[:google_stats] }
    Rails.logger.info "last_sync_status #{sync_stats.inspect}"
    save_sync_stats(sync_stats, SyncType::SYNC_CONTACTS)

    # Enable notification before doing any other operations.
    enable_notification(@google_account.account)

    # Send email after saving the status into db.
    send_success_email(@google_account.last_sync_status, options)
    return @google_account
  end

  def sync_contacts_import_export(overwrite_existing_user, group_ids, options)
    # Fetch all contacts from synced google contact group in the form of google response objects
    google_contacts = @google_account.fetch_latest_google_contacts(group_ids, SyncType::IMPORT_EXPORT)
    # Find or create User model object
    google_contacts_user_objects = @google_account.convert_to_user_objects(google_contacts)
    # Save or update the user if google contact has email associated with it.
    db_stats = update_db_contacts(google_contacts_user_objects, overwrite_existing_user)
    db_stats = fetch_db_stats(db_stats)
    # Find all DB contacts which got updated post last successful sync
    db_contacts = find_non_google_contacts
    # Export all updated FD users to google
    google_stats = @google_account.update_google_contacts(db_contacts, SyncType::IMPORT_EXPORT, true)
    # Export all google users to synced contact group in google.
    SidekiqWorker.enqueue(Integrations::GoogleContactsExportWorker, { google_account_id: @google_account.id, contacts: google_contacts, options: options })
    { db_stats: db_stats, google_stats: google_stats }
  end

  def sync_contacts_periodic_sync(overwrite_existing_user, group_ids)
    db_contacts = find_updated_db_contacts
    google_stats = @google_account.update_google_contacts(db_contacts, SyncType::SYNC_CONTACTS, false)
    db_stats = handle_import_and_remove_discrepancy(overwrite_existing_user, group_ids)
    { db_stats: db_stats, google_stats: google_stats }
  end

  def save_sync_stats(sync_stats, sync_type)
    @google_account.last_sync_time = Time.zone.now if sync_type == SyncType::SYNC_CONTACTS
    @google_account.last_sync_status = sync_stats
    @google_account.save! unless @google_account.new_record?
  end

  def find_updated_db_contacts
    last_sync_time = @google_account.last_sync_time
    sync_tag_id = @google_account.sync_tag_id
    if sync_tag_id.present?
      # If sync tag is not specified then users in db will not be pushed back to Google.
      # deletion handling is Disabled for now. Remove the deleted check in the query to enable it.
      update_tag_user_ids = @google_account.account.tag_uses.where(taggable_type: 'User', tag_id: sync_tag_id).pluck(:taggable_id)
      users = @google_account.account.all_users.where([' id IN (?) and updated_at > ?  and active = ? and helpdesk_agent = ?', update_tag_user_ids, last_sync_time, true, false])
    end
    users.presence ? users : []
  end

  def find_non_google_contacts
    sync_tag_id = @google_account.sync_tag_id
    if sync_tag_id.present?
      tagged_user_ids = @google_account.account.tag_uses.where(taggable_type: 'User', tag_id: sync_tag_id).pluck(:taggable_id)
      google_user_ids = GoogleContact.where(['account_id = ?', @google_account.account_id]).pluck(:user_id)
      if google_user_ids.length > 0
        conditions = ['id NOT IN (?) AND id IN (?) AND active = ? AND helpdesk_agent = ?', google_user_ids, tagged_user_ids, true, false]
      else
        conditions = ['id IN (?) AND active = ? AND helpdesk_agent = ?', tagged_user_ids, true, false]
      end
      users = @google_account.account.contacts.where(conditions)
    end
    users.presence ? users : []
  end

  def handle_import_and_remove_discrepancy(overwrite_existing_user, group_ids)
    g_contacts = @google_account.fetch_latest_google_contacts(group_ids, SyncType::SYNC_CONTACTS)
    fetched_db_stats = update_db_contacts(g_contacts, overwrite_existing_user)
    stats = fetch_db_stats(fetched_db_stats)
    stats
  end

  def fetch_db_stats(stats)
    agg_db_stats = [[0, 0, 0], [0, 0, 0]]
    stats.each_index do |i|
      stats[i].each_index do |j|
        agg_db_stats[i][j] = agg_db_stats[i][j] + stats[i][j]
      end
    end
    agg_db_stats
  end

  def contacts_signup(options = {})
    sync_tag_id = @google_account.sync_tag.id if @google_account.sync_tag.present?
    user = options[:user]
    if user.exist_in_db?
      return { stats: options[:stats], err_stats: options[:err_stats] } unless options[:overwrite_existing_user] && (sync_tag_id.blank? || user.tagged?(sync_tag_id))
      return update_existing_user(options, user)
    end
    create_new_user(user, options)
  end

  def create_new_user(user, options)
    added = user.signup # This method will take care of properly saving and sending activation instructions if needed etc.
    added ? options[:stats][0] += 1 : options[:err_stats][0] += 1
    Rails.logger.info "User #{user.email} signup successful :: #{added}, errors: #{user.errors.full_messages}"
    { stats: options[:stats], err_stats: options[:err_stats]}
  end

  def update_existing_user(options, user)
    updated = update_user_attributes(user)
    updated ? (user.deleted ? options[:stats][2] += 1 : options[:stats][1] += 1) : (user.deleted ? options[:err_stats][2] += 1 : options[:err_stats][1] += 1)
    destroy_google_contact(user)
    Rails.logger.info "User #{user.email} update successful :: #{updated}, errors: #{user.errors.full_messages}"
    { stats: options[:stats], err_stats: options[:err_stats]}
  end

  def update_user_attributes(user)
    # filter freshid attibutes and save in freshid
    user.save_freshid_attributes! if @google_account.account.freshid_org_v2_enabled?
    user.save
  end

  def destroy_google_contact(user)
    return unless user.deleted
    g_c = GoogleContact.where(['user_id = ? AND google_account_id = ?', user.id, @google_account.id]).first
    g_c.destroy
  end

  def update_db_contacts(updated_goog_contacts_hash, overwrite_existing_user = true)
    stats = [0, 0, 0]; err_stats = [0, 0, 0]
    account = @google_account.account
    updated_goog_contacts_hash.each do |user|
      unless user.blank? or account.blank? or user.email.blank?
        begin
          stats_info = contacts_signup({ user: user, stats: stats, err_stats: err_stats, overwrite_existing_user: overwrite_existing_user })
          stats = stats_info[:stats]
          err_stats = stats_info[:err_stats]
        rescue => e
          Rails.logger.error "Problem in updating google contact #{user.email}. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
        end
      end
    end
    Rails.logger.debug "Finished update_db_contacts #{stats}  #{err_stats}"
    return stats, err_stats
  end
end
