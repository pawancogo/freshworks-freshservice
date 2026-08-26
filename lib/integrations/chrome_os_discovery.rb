# frozen_string_literal: true
module Integrations
  class ChromeOsDiscovery
  include Integrations::OauthHelper

  RESPONSE_STATUS = {:success => 200, :failure => 500}
  USER_TYPE_UNMANAGED = {"USER_TYPE_UNMANAGED" => "Unmanaged user"}
  EXCLUDED_VOLUME_IDS = %r{/fuse/}

  def initialize google_account
    @google_account = google_account
    @account = Account.current
		RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::CHROME_CONNECTOR_AUTHOR]
  end

  def fetch(page_token = nil, batch_no = 1, retry_count )
    begin
      res = fetch_chromedevices(page_token)
      responsehash = JSON.parse(res.body)
      resp_status = ""
      if res.is_a?(Net::HTTPSuccess)
        process_response responsehash
        resp_status = RESPONSE_STATUS[:success]
      else
        Rails.logger.error "Error in ChromeOS Discovery API. account_id = #{@account.id}. #{responsehash['error']['message']}"
        error = { code: responsehash['error']['code'] , message: responsehash['error']['message'] }
        if error[:message].include?('Invalid Input') && (retry_count <= 5)
          sync_status = { 
            :status => :progress, 
            :batch_no => batch_no
          }
          Rails.logger.error "Enqueue job in 20 mins acc_id = #{@account.id} batch_no = #{batch_no}"
          #Enqueue job to resume batches
          SidekiqWorker.enqueue_at(20.minutes.from_now, ChromeDeviceUpdater, { account_id: @account.id, google_account_id: @google_account.id, batch_number: batch_no, retry: true, retries: retry_count + 1})
        else
          sync_status = { 
            :status => :failed, 
            :error => get_error_status(error[:code]), 
            :error_message => error[:message].truncate(100), 
            :error_code => error[:code],
            :batch_no => batch_no
          }
        end
        resp_status = RESPONSE_STATUS[:failure]
      end
      { :next_page_token => responsehash['nextPageToken'], :status => resp_status }
    rescue => error
      sync_status = { 
        :status => :failed, 
        :error => get_error_status(500), 
        :error_message => error.message.truncate(100),
        :batch_no => batch_no
      }
      NewRelic::Agent.notice_error(error,{:google_account_id => @google_account.id })
    ensure
      if sync_status.present?
        Rails.logger.info "ChromeOS Discovery account_id = #{@account.id} -> last_sync_status #{sync_status.inspect}"
        @google_account.last_sync_status = sync_status
        @google_account.save!
      end
    end
  end

  def retrieve_pageToken(batch_no)
    begin
      pageNo = 1
      page_token = nil
      begin
        res = fetch_chromedevices(page_token)
        responsehash = JSON.parse(res.body)
        page_token = responsehash['nextPageToken']
        return page_token if pageNo == batch_no
        pageNo += 1
      end while page_token.present?
    rescue => error
      sync_status = { :status => :failed, :error => get_error_status(500), :error_message => error.message.truncate(100)}
      NewRelic::Agent.notice_error(error,{:google_account_id => @google_account.id })
      Rails.logger.info "ChromeOS Discovery page token generation error account_id = #{@account.id} -> last_sync_status #{sync_status.inspect}"
      @google_account.last_sync_status = sync_status
      @google_account.save!
    end
  end

  private


    def fetch_chromedevices(page_token=nil)
      href = "https://www.googleapis.com/admin/directory/v1/customer/my_customer/devices/chromeos?maxResults=100"
      href = href + "&pageToken=#{page_token}" if page_token.present?
      token = get_oauth2_access_token(Integrations::Constants::APP_NAMES[:"chrome-connector"], @google_account.secret, Integrations::Constants::APP_NAMES[:"chrome-connector"]).token
      params = { :headers => {'Authorization' => "Bearer #{token}"}}
      response = Utils::Http::HttpUtil.new(href, params).execute_get(false)
      Rails.logger.info("Google API response for account_id: #{Account.current.id} with page_token: #{page_token} and response: #{JSON.parse(response.body)}")
      response
    end

    def convert_bytes_to_gb(value, round_off = 0)
      return nil unless value.present? && value.is_a?(Numeric)
      convertion_value = (1024 * 1024 * 1024).to_f
      (value / convertion_value).round(round_off)
    end

    def calculate_disk_space(disk_volume_reports)
      return nil unless disk_volume_reports.present? && disk_volume_reports.is_a?(Array)
      volume_info = disk_volume_reports.first.try(:[], "volumeInfo")
      total_space = volume_info.inject(0) do |space, item|
        item["volumeId"].match?(EXCLUDED_VOLUME_IDS) ? space : space + item["storageTotal"].to_i
      end
      convert_bytes_to_gb(total_space)
    end

    def parse_last_login_by(recent_users)
      return nil unless recent_users && recent_users.is_a?(Array)
      USER_TYPE_UNMANAGED[recent_users[0].try(:[], "type")] || recent_users[0].try(:[], "email")
    end

    def generate_hash(device)
      begin
        parsed_asset_hash = {
          'Device' => {
            'name' => device['serialNumber'],
            'type' => 'Laptop',
            'serial_number' => device['serialNumber'],
            'model' => device['model'],
            'acquisition_date' => DateTime.parse(device['lastEnrollmentTime']),
            'description' => "Device ID: #{device['deviceId']}\nNotes: #{device['notes']}",
            'location' => device['annotatedLocation'],
            'status' => device['status'],
            'last_audit_time' => (Account.current.itam_rate_limit? ? device['lastSync'] : Time.zone.now),
            'user' => device['annotatedUser'],
            'mac_address' => device['macAddress']
          },
          'OperatingSystem' => {
            'os' => 'ChromeOS',
            'os_version' => device['osVersion']
          },
          'ComputerInfo' => {
            'memory' => convert_bytes_to_gb(device['systemRamTotal']&.to_i, 1),
            'disk_space' => calculate_disk_space(device["diskVolumeReports"]),
            'last_login_by' => parse_last_login_by(device["recentUsers"])
          }
        }
        parsed_asset_hash
      rescue => error
          Rails.logger.error "Error while parsing Chrome device data. #{error}"
      end
    end

    def process_response responsehash
      responsehash['chromeosdevices'].each do |device|
        item = generate_hash(device)
        begin
          Cmdb::Client::DiscoveryHandler.new({current_account: @account, discovery_data: item, chrome_connector_discovery: @google_account}).process_data
        rescue => error
          Rails.logger.error "Error processing chrome device account_id = #{@account.id}. #{device['deviceId']} #{error}"
        end
      end
    end

    def get_error_status(error_code)
      case error_code
        when 400,403
          :no_access
        else
          :default
      end
    end
  end
end
