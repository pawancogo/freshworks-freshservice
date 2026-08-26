# frozen_string_literal: true
module Import
  class ValidateWorker < Struct.new(:params)
    include Import::Csv::FileUtil
    include Import::Constants
    attr_accessor :username, :password, :attachment_urls, :csv_path, :email, :admin_user_name

    def perform
      @username = params[:username]
      @password = params[:password]
      @attachment_urls = params[:attachment_urls]
      @email = params[:email]
      @admin_user_name = params[:name]
      out_dir = Rails.root.join('tmp/validation_reports').to_s # converting Pathname obj to str
      FileUtils.mkdir_p out_dir
      @csv_path = File.join(out_dir, "#{Time.now.to_i}.csv")
      validate_urls
    end

    def validate_urls
      headers = ['URL', 'Status Code', 'Message']
      CSVBridge.open(csv_path, 'wb+', col_sep: ',') do |csv|
        csv << headers
        attachment_urls.each do |attachment_url|
            begin
              url = URI::DEFAULT_PARSER.escape(attachment_url.strip).gsub('%25', '%').gsub('%22', '')
              Timeout.timeout(MAX_TIMEOUT_FOR_ATTACHMENT) do
                @file = RemoteFile.new(url, username, password)
              rescue URI::InvalidURIError # If bad URI(is not URI?)
                url = Addressable::URI.parse(Addressable::URI.encode(url))
                @file = RemoteFile.new(url, username, password)
              end
              status_code, message = @file.get_uri.status # ["200", "OK"]
              csv << [attachment_url, status_code, message]
            rescue => e
              csv << [attachment_url, 'N/A', e.message]
            ensure
              @file&.close
              @file&.unlink
            end
          end
      end
      notify_user
    rescue => e
      Rails.logger.info("Exception in validate_urls - #{e.message} - #{e.backtrace.join(', ')}")
      notify_user(false)
    ensure
      FileUtils.rm_f(csv_path)
    end

    def notify_user(successful = true)
      if successful
        DataExportMailer.attachment_url_validation_report({email: email, name: admin_user_name, file_path: csv_path}).deliver_custom
        return
      end
      # notifying the exception
      DataExportMailer.data_export_failure({
        from: Helpdesk::EMAIL[:from],
        subject: 'URL Validation failed',
        to: email,
        content: "Hi #{admin_user_name},\n\nURL Validation failed due to some internal error(s).\nPlease check with Support team.\nRegards,\nSupport.\n"
      }).deliver_custom
    end
  end
end
