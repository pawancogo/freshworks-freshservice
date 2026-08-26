class Cmdb::Locations < BaseWorker
  include Itil::RedisKeys
  include Itil::OthersRedis
  include Cmdb::CmdbConstants
  include ImportUtil
  include Helpdesk::ToggleEmailNotification

  sidekiq_options queue: :configItemsImport

  ERROR_MSG = {"name can't be blank" => ['name', 'cmdb.location_import.errors.name_is_blank'],
               'parent_name_is_blank' => ['cmdb.location.parent', 'cmdb.location_import.errors.parent_name_is_blank'],
               'name is too long (maximum is 255 characters)' => ['name', 'cmdb.location_import.errors.name_is_too_long'],
               'more_then_4_level_hierarchy_not_allowed' => ['cmdb.location.parent', 'cmdb.location_import.errors.more_then_4_level_hierarchy_not_allowed'],
               'email is invalid' => ['email', 'cmdb.location_import.errors.email_is_invalid'],
               'email is too long (maximum is 255 characters)' => ['email', 'cmdb.location_import.errors.email_is_too_long'],
               'failed_to_add_location' => ['cmdb.location.parent', 'cmdb.location_import.errors.failed_to_add_location'],
               'duplicate_location' => ['name', 'cmdb.location_import.errors.duplicate_location'],
               'parent_name_is_too_long' => ['cmdb.location.parent', 'cmdb.location_import.errors.parent_name_is_too_long'],
               "email can't be blank" => ['email', 'cmdb.location_import.errors.email_is_blank'],
               'phone is too long (maximum is 255 characters)' => ['phone', 'cmdb.location_import.errors.phone_is_too_long'],
               'contact_name is too long (maximum is 511 characters)' => ['cmdb.location.contact_name', 'cmdb.location_import.errors.contact_name_is_too_long']
  }

  def perform(locations_params)
    @account = Account.current
    initialize_redis_keys
    @parent_hash = {}
    unless get_others_redis_key @import_restart_key
      @failed_count = 0
      @failure_hash = {}
      read_file locations_params[:file_path]
      @rows.shift
      set_others_redis_key(@import_restart_key, 0)
      @rows.each.with_index(2) do |row, row_index|
        begin
          process_location(row, locations_params)
        rescue => err
          handle_error(err, row_index)
        end
      end
    end

  ensure
    set_others_hash_key(@redis_key, :import_in_progress, false)
    @account.locations_import && @account.locations_import.destroy
    User.reset_current_user
    remove_others_redis_key(@import_restart_key)
  end

  def initialize_redis_keys
    @redis_key ||= Redis::RedisKeys.key(:cmdb_locations_import, @account.id)
    @failure_redis_key = Redis::RedisKeys.key(:cmdb_locations_import_failure, @account.id)
    @import_restart_key = Redis::RedisKeys.key(:cmdb_locations_import_restart, @account.id)
  end

  def process_location(row, locations_params)
    location_map = load_attributes(row, locations_params[:locations]['fields'])
    validate_location(location_map)
    location = find_location(location_map)
    if location
      update_location(location, location_map)
    else
      add_location(location_map)
    end
  end

  def handle_error(err, row_index)
    increment_redis_key(:failed)
    err_msg = get_err_msg(err)
    if @failed_count < MAX_FAILED_DISPLAY_COUNT
      # To handle the error message I18n translation
      set_others_redis_rpush(@failure_redis_key, "#{err_msg[0]}~#{row_index}~#{err_msg[1]}", 3600)
      @failure_hash[row_index] = err_msg
    end
    @failed_count += 1
    Rails.logger.debug "Locations Import exception: #{err.message} \n"
  end

  def validate_location(location_map)
    location_validator = Cmdb::LocationImportValidation.new(location_map)
    raise_validation_error(location_validator) unless location_validator.valid?
    raise 'duplicate_location' if find_location_in_hash(location_map[:name], location_map[:parent])
  end

  def update_location(location, location_map)
    location_hash = map_location_attributes(location_map)
    location_hash[:parent_id] = location.parent_id
    increment_redis_key(:updated) if location.update!(location_hash)
  end

  def add_location(location_map)
    new_location = fetch_location(location_map)
    increment_redis_key(:added) if new_location.save!
  end

  # This method will add parent hierarchy if not present
  def find_location(location_map)
    ancestry = nil
    if @parent_hash[location_map[:parent]]
      ancestry = @parent_hash[location_map[:parent]][:id]
    elsif !location_map[:parent].blank?
      ancestry = create_new_parent(location_map)
    end
    Cmdb::Location.find_by(name: location_map[:name].strip, ancestry: ancestry)
  end

  def create_new_parent(location_map)
    ancestry = nil
    parent_ancestry = nil
    parent_location_list = location_map[:parent].split('/')
    parent_location_list.each do |parent|
      location = Cmdb::Location.find_by(name: parent.strip, ancestry: ancestry)
      if !location
        location = Cmdb::Location.new(name: parent, ancestry: ancestry)
        raise 'failed_to_add_location' unless location.save
      end
      ancestry = location.ancestry ? location.ancestry + '/' + location.id.to_s : location.id.to_s
      parent_ancestry = location.ancestry ? parent_ancestry + '/' + parent : parent
      @parent_hash[parent_ancestry] = {id: ancestry, child_list: []} if !@parent_hash.include?(parent_ancestry)
    end
    ancestry
  end

  def increment_redis_key(hash_key)
    increment_others_hash_key(@redis_key, hash_key)
  end

  def fetch_location(location_map)
    location_hash = map_location_attributes(location_map)
    new_location = @account.cmdb_locations.build(location_hash)
    parent = location_map[:parent]
    unless parent.blank?
      new_location.ancestry = @parent_hash[parent][:id]
      @parent_hash[parent][:child_list].append(new_location.name)
    end
    new_location
  end

  def find_location_in_hash(name, parent_hierarchy)
    @parent_hash[parent_hierarchy] && @parent_hash[parent_hierarchy][:child_list].include?(name)
  end

  def map_location_attributes(location_map)
    location_hash = {name: location_map[:name],
                     contact_name: location_map[:contact_name],
                     email: location_map[:email],
                     phone: location_map[:phone],
                     parent_id: '',
                     address_attributes: {first_name: '', last_name: '', address1: location_map[:address1], address2: location_map[:address2],
                                          city: location_map[:city], state: location_map[:state], country: location_map[:country], zip: location_map[:zip]}
    }
  end

  def load_attributes(row, fields)
    location_map = {}
    Cmdb::LocationsImportConstant::DEFAULT_FIELDS.each do |key, value|
      location_map[key] = row[fields[value].to_i] unless fields[value].blank?
    end
    location_parents = location_map[:parent] ? location_map[:parent].split('/') : []
    parent_ancestry = nil
    location_parents.each do |parent|
      parent_ancestry = parent_ancestry ? parent_ancestry + '/' + parent.strip : parent.strip
    end
    location_map[:parent] = parent_ancestry
    location_map
  end

  def get_err_msg(err)
    err_msg = ERROR_MSG[err.message] ? ERROR_MSG[err.message] : ERROR_MSG['failed_to_add_location']
    ( err_msg.size == 2 ) ? [I18n.t(err_msg[0]), I18n.t(err_msg[1])] : ['-', I18n.t(err_msg[0])]
  end

  def raise_validation_error(location_validator)
    raise "name #{location_validator.errors.messages[:name][0]}" if location_validator.errors.messages[:name]
    raise "email #{location_validator.errors.messages[:email][0]}" if location_validator.errors.messages[:email]
    raise "#{location_validator.errors.messages[:parent][0]}" if location_validator.errors.messages[:parent]
    raise "contact_name #{location_validator.errors.messages[:contact_name][0]}" if location_validator.errors.messages[:contact_name]
    raise "phone #{location_validator.errors.messages[:phone][0]}" if location_validator.errors.messages[:phone]
  end
end
