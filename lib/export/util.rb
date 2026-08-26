module Export::Util
  include Rails.application.routes.url_helpers
  include HashUtil
  CSV_INJECTOR_REGEX = /^[\=\+\-\@]|[\"\'\`\,]/
  BATCH_EXPORT_MODULES = %w(users tickets)
  ACCOUNT_LEVEL_EXPORT_MODULES = %w(departments companies workspace)
  WORKSPACE_LEVEL_EXPORT_MODULES = %w(solutions groups problems changes releases config_items)
  BATCH_EXPORT_ARCHIVED_MODULES = %w(archived_tickets)
  EXPORT_DEFAULT_TERMINATION = 3.days.to_i
  ACCOUNT_EXPORT_PREFIX = 'account_exports'

  def check_and_create_export(type, options = {})
    limit_data_exports type
    source = DataExport::EXPORT_TYPE[type.to_sym]
    @data_export = Account.current.data_exports.new(
                                  source: source,
                                  user_id: User.current.try(:id),
                                  status: DataExport::EXPORT_STATUS[:started],
                                )
    service = Export::Options::ExportOptionsServiceRegistry.fetch_service(source)

    if service.audit_enabled? && options.present?
      client_ip = options.delete(:client_ip)
      @data_export.client_ip = client_ip if client_ip
      @data_export.options = options
    end

    @data_export.save
  end

  def limit_data_exports type
    acc_export = User.current.data_exports.send("#{type.to_s}_export")
    acc_export.first.destroy if acc_export.count >= DataExport::TICKET_EXPORT_LIMIT
  end

  def create_file(format, file_string, type, file_name_prefix = "")
    file_path = generate_file_path(type, format, file_name_prefix)
    if format.eql?("xlsx")
      file_string.serialize(file_path)
    elsif format.eql?('csv')
      write_csv_file(file_string, file_path)
    else
      write_file(file_string, file_path)
    end
    file_path
  end

  def create_and_zip_files(format, files_meta, type)
    file_list = []
    files_meta.map { |meta| file_list << create_file(format, meta[1], type, "#{meta[0]}-") } # meta => [file_name_prefix, file_string]
    return file_list[0] if file_list.length == 1 # skip zip if only one file is generated
    zip_file_path = generate_file_path(type, 'zip')
    zip_files(zip_file_path, file_list)
    remove_zip_file_list(file_list)
    zip_file_path
  end

  def export_created_file(file)
    @data_export.file_created!
    build_attachment(file)
    remove_export_file(file)
  end

  def build_file(file_string, type, format = "csv")
    # this is to support compatibility between workers and app instance during deployment
    format = format.eql?("xls") ? 'xlsx' : format
    file_builder = file_string.is_a?(Array) ? 'create_and_zip_files' : 'create_file'
    file = send(file_builder, format, file_string, type)
    export_created_file(file)
  end

  def write_file file_string, file_path
    File.open(file_path , "wb") do |f|
      f.write(file_string)
    end
  end

  def write_csv_file(file_string, file_path)
    # https://stackoverflow.com/a/47098902 - \uFEFF BOM is used here to indicate MS Excel that the encoding is utf-8
    File.open(file_path , "wb") do |f|
      f.write("\uFEFF#{file_string}".force_encoding('utf-8'))
    end
  end

  def write_file_from_remote(url, path_to_write)
    File.open(path_to_write, 'wb') do |file|
      file.binmode
      HTTParty.get(url, stream_body: true) do |content|
        file.write(content)
      end
    end
  end

  def zip_files(zip_file_path, file_list)
    Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
      file_list.each do |file|
        zipfile.add(File.basename(file), file)
      end
    end
  end

  def generate_file_path(type, format, name_prefix = "")
    output_dir = "#{Rails.root}/tmp/export/#{Account.current.id}/#{type}"
    FileUtils.mkdir_p(output_dir)
    # Sanitize name_prefix
    # Example: workspace "IT - Operations / Fundraising" would produce
    safe_prefix = name_prefix.to_s
                  .gsub(/[\x00-\x1F\x7F]/, "") # Remove control chars
                  .gsub(%r{[/\<>:"|?*]}, " - ") # Replace forbidden chars
                  .gsub(/\s+/, " ") # Collapse whitespace
                  .strip # Remove leading/trailing spaces
                  .gsub(/[.\s]+$/, "") # Remove trailing dots/spaces (Windows)
                  .presence || "export" # Fallback for empty result
    file_path = "#{output_dir}/#{safe_prefix}#{type.pluralize}-#{Time.zone.now.strftime("%B-%d-%Y-%H:%M")}.#{format}"
    file_path
  end

  def build_attachment(file_path)
    file = File.open(file_path,  'r')
    attachment = @data_export.build_attachment(:content => file, :account_id => Account.current.id)
    attachment.skip_file_type_validation = true
    attachment.skip_virus_detection = true if can_exclude_virus_validation?
    attachment.save!
    @data_export.file_uploaded!
  end

  def remove_export_file(file)
    FileUtils.rm_f(file)
    @data_export.completed!
  end

  def remove_zip_file_list(file_list)
    file_list.each { |file| FileUtils.rm_f(file) }
  end

  def hash_url portal_url
    Rails.application.routes.url_helpers.download_file_url(@data_export.source,
              file_hash(@data_export.id),
              host: portal_url, 
              protocol: Account.current.url_protocol
            )
  end

  def file_hash(export_id)
    file_hash = digest_hash("#{export_id}#{Time.now.to_f}")
    @data_export.save_hash!(file_hash)
    file_hash
  end

  def escape_html(val)
    ((val.blank? || val.is_a?(Integer)) ? val : CGI::unescapeHTML(val.to_s).gsub(/\s+/, " "))
  end

  def escape_csv_injection(val)
    return val unless vulnerable_csv_data?(val)
    "\"'#{val.gsub('"', '""')}\""
  end

  def vulnerable_csv_data?(val)
    return false if val.blank?
    CSV_INJECTOR_REGEX.match?(val)
  end

  # created below for account export
  def write_to_file(filename, res_data)
    Rails.logger.info "Uploading file in s3 for #{filename} to account #{@current_account.id}"
    @out_dir ||= "#{Rails.root}/tmp/#{@current_account.id}/#{Workspace.current.name}"
    FileUtils.mkdir_p(@out_dir) unless File.exist?(@out_dir)
    file_path = File.join(@out_dir, filename)
    File.open(file_path, 'w') { |f| f.write(res_data) }
    upload_in_s3(file_path)
  end

  # The below is for batch iteration in tickets status completion like started/completed.
  # If all batches would get complete, then export completion will be performed

  BATCH_EXPORT_MODULES.each do |entity|
    define_method "update_#{entity.singularize}_batch_status" do |batch, status| # update_user_batch_status, update_ticket_batch_status
      Rails.logger.info "update_#{entity}_batch_status : bat=#{batch}, st=#{status} for account: #{Account.current.id} in ws: #{Workspace.current.name}"
      load_data_export
      batch_key = batch_redis_key(entity.camelize, batch)
      BaseRedis::SpamWatcher.add_to_hash(send("account_#{entity}_key"), batch_key, status)
    end
  end

  BATCH_EXPORT_ARCHIVED_MODULES.each do |entity|
    define_method "update_#{entity.singularize}_batch_status" do |batch, status| # update_user_batch_status, update_ticket_batch_status
      Rails.logger.info "update_#{entity}_batch_status : batch=#{batch}, st=#{status} for account: #{Account.current.id}"
      load_archived_export
      batch_key = batch_redis_key(entity.camelize, batch)
      BaseRedis::SpamWatcher.add_to_hash(send("account_#{entity}_key"), batch_key, status)
    end
  end

  def load_data_export
    @data_export ||= @current_account.data_exports.data_backup[0]
  end

  def load_archived_export
    @data_export ||= @current_account.data_exports.archived_data_backup[0]
  end

  def batch_status(entity, batch)
    load_data_export
    batch_key = batch_redis_key(entity.camelize, batch)
    redis_hash = send("account_#{entity}_key")
    BaseRedis::SpamWatcher.get_value_from_hash_key(redis_hash, batch_key).to_i
  end

  def export_completed?(module_name)
    BaseRedis::SpamWatcher.key_exists?(export_status_key(module_name)) # for idempotency
  end

  def upload_in_s3(file_path, s3_path = nil)
    # CloudAdapter::Storage.store("#{@current_account}/#{file_path}",File.read("#{file_path}"), S3_CONFIG[:bucket])
    s3_path ||= "#{ACCOUNT_EXPORT_PREFIX}/#{@current_account.id}/#{Workspace.current.name}/#{file_path.split("/").last}"
    CloudAdapter::Storage.store(s3_path, File.read("#{file_path}"), S3_CONFIG[:bucket])
    delete_local_file(file_path)
  end

  def delete_local_file(file_path)
    Rails.logger.info "Deleting file from #{file_path} to account #{@current_account.id}"
    FileUtils.rm_f(file_path) if File.exist?(file_path)
  end

  def update_export_count(module_name, offset = nil)
    BaseRedis::SpamWatcher.set_key_and_expiry(export_status_key(module_name), true, EXPORT_DEFAULT_TERMINATION) # for tracking the completion of entities other than tkts & users
    # BaseRedis::SpamWatcher.add_to_hash(file_key, module_name, offset)
  end

  def batch_redis_key(module_name, batch, offset = nil)
    offset ? "#{module_name}#{batch}_#{offset}" : "#{module_name}#{batch}"
  end

  def remove_hash_values(remove_account_level_key: true)
    BaseRedis::SpamWatcher.remove_key(account_users_key)
    BaseRedis::SpamWatcher.remove_key(account_tickets_key)
    BaseRedis::SpamWatcher.remove_key(file_key)
    Current::AttachmentUrlExtension.disable_url_extension!
    return unless remove_account_level_key # true if export completes or terminates
    clear_export_status_keys # for all modules
  end

  def remove_archived_hash_values
    BaseRedis::SpamWatcher.remove_key(account_archived_tickets_key)
    BaseRedis::SpamWatcher.remove_key(archived_file_key)
    Current::AttachmentUrlExtension.disable_url_extension!
  end

  def batch_offset_hash(entity_type)
    Redis::RedisKeys.multi_key(:export_batch_offset, entity_type, Account.current.id) # EXPORT_BATCH_OFFSET:tickets:617807
  end

  def clear_export_status_keys
    export_status_keys = ACCOUNT_LEVEL_EXPORT_MODULES.map { |mod| "#{mod}_#{Account.current.id}" }

    Account.current.workspaces_from_cache.each do |ws|
      export_status_keys.concat(WORKSPACE_LEVEL_EXPORT_MODULES.map { |mod| "#{mod}_#{Account.current.id}_#{ws.id}" })
    end

    export_status_keys += BATCH_EXPORT_MODULES.map { |mod| batch_offset_hash(mod) }

    BaseRedis::SpamWatcher.remove_multiple_keys(export_status_keys)
  end

  def export_status_key(module_name)
    key = "#{module_name}_#{Account.current.id}"
    ACCOUNT_LEVEL_EXPORT_MODULES.include?(module_name.to_s) ? key : "#{key}_#{Workspace.current.id}"
  end

  def account_tickets_key
    @data_export.export_ticket_status_hash
  end

  def account_users_key
    @data_export.export_user_status_hash
  end

  def account_archived_tickets_key
    @data_export.export_archived_ticket_status_hash
  end

  def file_key
    @data_export.export_data_hash
  end

  def archived_file_key
    @data_export.export_archived_data_hash
  end

  def can_exclude_virus_validation?
    MemoizeUntil.min(:can_exclude_virus_validation) do
      BaseRedis.get_key(Itil::RedisKeys::TKT_EXPORT_WITHOUT_VIRUS_VALIDATION).to_s.to_bool
    end
  end

  def clean_up_s3_folders
    # Clearing previous export's files
    Account.current.workspaces_from_cache.each do |workspace|
      old_prefix = "#{Account.current.id}/#{workspace.name}/"
      Rails.logger.info("Cleaning up old_prefix - #{old_prefix}")
      CloudAdapter::Storage.batch_delete_with_prefix(old_prefix, S3_CONFIG[:bucket])
      # Cleaning up new-prefix
      new_prefix = "#{ACCOUNT_EXPORT_PREFIX}/#{old_prefix}"
      Rails.logger.info("Cleaning up new_prefix - #{new_prefix}")
      CloudAdapter::Storage.batch_delete_with_prefix(new_prefix, S3_CONFIG[:bucket])
    end
  end

  def empty_batch_processing_queue
    batch_processing_queue = 'data_batch_export'.freeze
    newrelic_begin_rescue do
      Sidekiq::Queue.new(batch_processing_queue).each do |job|
        job.delete if job.args[0]['account_id'].to_i == @current_account.id
      end
    end
  end
end
