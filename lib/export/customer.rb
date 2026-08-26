require 'csv'
class Export::Customer < Export::UserExportBase

  def initialize(csv_hash, portal_url, type)
    @csv_hash = csv_hash.each { |k,v| csv_hash[k] = strip_formula_injection(v) }
    @portal_url = portal_url
    @type = type
  end

  def export_contact_details(user_ids)
    @contact_details = true
    @user_ids = user_ids
    @headers = @csv_hash.keys
    build_csv_string
  end

  def export_data(all_contacts, client_ip, data_hash)
    @all_contacts = all_contacts
    @data_hash = data_hash || []
    csv_string = ""
    @headers = delete_invisible_fields
    unless @csv_hash.blank?
      csv_string = build_csv_string
    end

    check_and_create_export(@type, get_options(client_ip))
    build_file(csv_string, @type)
    
    DataExportMailer.customer_export({
      user:   User.current, 
      domain: @portal_url,
      url:    hash_url(@portal_url),
      type:   @type
    }).deliver_custom
  rescue => e
    NewRelic::Agent.notice_error(e)
    puts "Error  ::#{e.message}\n#{e.backtrace.join("\n")}"
    @data_export.failure!(e.message + "\n" + e.backtrace.join("\n"))
  end

  def get_options(client_ip)
    Export::Options::Requester::Service.build_options({
      exported_fields: @csv_hash,
      all_contacts: @all_contacts,
      client_ip: client_ip
    })
  end

  private

    def map_csv(csv)
      fetch_users.find_each do |record|
        csv_data = []
        @headers.each do |val|
          data = strip_formula_injection(get_field_value(@csv_hash[val].to_sym, record)) if record.respond_to?((@csv_hash[val] == 'workspace_id') ? 'tagged_workspace_id' : @csv_hash[val])
          csv_data << escape_html(data)
        end
        csv << csv_data if csv_data.any?
      end
    end

    def fetch_users
      if @contact_details
        Account.current.all_contacts.where(id: @user_ids)
      else
        query = (@all_contacts ? Account.current.public_send("all_#{@type.pluralize}")&.where('string_uc04 is null and delta is true').includes(preload_associations) : Account.current.public_send(@type.pluralize).includes(preload_associations))
        ExportHelper.update_query_for_workspace_scope(query, @data_hash, :member_workspaces)
      end
    end

    def build_csv_string
      CSVBridge.generate do |csv|
        csv << @headers
        map_csv(csv)
      end
    end

    def preload_associations
      associations = []
      @csv_hash.each do |_key, value|
        case value
        when 'location_name'.freeze
          associations.push(:location)
        when 'reporting_manager'.freeze
          associations.push(:flexifield)
        end
      end
      associations
    end

    def get_field_value(field, record)
      case field
        when :deleted
          !record.safe_send(:deleted)
        when :reporting_manager
          get_manager_email(field, record)
      when :workspace_id
        record.public_send(:tagged_workspace_id)
      else
          formatted_value(field, record)
      end
    end

    def delete_invisible_fields
      headers = @csv_hash.keys
      headers.delete_if{|header_key|
        !visible_fields.include?(@csv_hash[header_key])
      }
      headers
    end

    def visible_fields
      @fields ||= export_customer_fields(@type).collect {|key| key[:value] }
    end
end