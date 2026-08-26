# frozen_string_literal: true
class SubscriptionAdmin::Imports::ValidateCsvController < SubscriptionAdmin::ImportsController
  include Import::Csv::FileUtil
  before_action :check_file_type, only: :validate_csv

  def validate_csv
    select_shard do
      begin
        @account = Account.find_by(full_domain: find_domain).make_current
        attachment = @account.attachments.create(content: params[@source][:file], description: 'sample attachment')
        check_attachment_for_virus(attachment)
        @csv_file = save_csv(@account, attachment)
        @csv = fetch_csv
        render partial: 'display_csv'
      rescue => err
        flash[:error] = err.message.eql?(VIRUS_ERROR) ? VIRUS_ERROR : "Please enter the valid details to start validation. Exception found: #{err.message}"
        Rails.logger.info "Exception occured while validating CSV: #{err.message}"
        redirect_to admin_imports_path(source: 'validate_csv')
      ensure
        attachment&.destroy
        Account.reset_current
      end
    end
  end

  def validate_url
    begin
      username = params[:csv][:username].blank? ? nil : params[:csv][:username].strip
      password = params[:csv][:password].blank? ? nil : params[:csv][:password].strip
      attachment_urls = params[:csv][:attachment_urls].split(',')
      GlobalSidekiqWorker.enqueue(ValidateAttachmentUrls, {
        username: username,
        password: password,
        attachment_urls: attachment_urls,
        email: current_user.email,
        name: current_user.name
      })
      flash[:notice] = 'Attachments report will be sent to your mail shortly!'
    rescue => e
      FsLogger.import("#{e.backtrace.join(', ')}")
      flash[:error] = "Sorry, Attachment(s) validation failed due to #{e.message}. Please check."
    ensure
      redirect_to admin_imports_path(source: 'validate_csv')
    end
  end

  private

  def check_file_type
    content_type = params[@source][:file]&.content_type
    return if content_type&.ends_with?('csv')
    flash[:error] = 'File should be in CSV format'
    redirect_to admin_imports_path(source: 'validate_csv')
  end

  def fetch_csv
    @csv_data = CSV.readlines(@csv_file, headers: true, quote_char: '~')
    @slicing_size = [Import::Constants::MAX_CSV_RECORDS_FOR_VALIDATION, @csv_data&.size].min
    delete_csv_file(@csv_file) if @csv_file
    @csv = @csv_data[-@slicing_size..-1].reverse
  end
end
