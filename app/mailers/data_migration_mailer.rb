# frozen_string_literal: true
class DataMigrationMailer < ApplicationMailer
  include EmailHelper
  layout 'email_font'

  def data_migration_failure(options = {})
    set_email_config
    headers = {
        subject: "Tickets Transfer Failed for #{Account.current.host}",
        from: Account.current.default_friendly_email,
        to: User.current.email
    }
    headers.merge!(make_header('Tickets Transfer Failure', Account.current.id, TRANSACTION))
    @content = I18n.t('export_data.ticket_export.data_migration_failure')

    mail(headers) do |part|
      part.html { render 'custom_mailer/custom_email' }
    end
  end

  def data_migration_success(options = {})
    begin
      set_email_config
      @success_count = options[:success_count]
      @total_count = options[:total_count]
      @module = options[:module].capitalize
      @content = I18n.t("export_data.#{options[:module]}_export.data_migration_completed", workspace: options[:target_workspace].name)
      data_migration = options[:data_migration]
      @user = data_migration.created_by
      attach_migration_file(data_migration)
      mail(data_migration_success_header) do |part|
        part.html { render 'data_migration_success', formats: [:html] }
      end
    rescue => e
      Rails.logger.error("Error while sending data_migration_success email - #{e.message}, #{e.backtrace}")
    end
  end

  private

  def attach_migration_file(data_migration)
    data_migration.attachments.each do |attachment|
      attachments[attachment.content_file_name] = {
        mime_type: attachment.content_content_type,
        content: Paperclip.io_adapters.for(attachment.content).read
      }
    end
  end

  def data_migration_success_header
    {
        subject: "#{@module} Transfer Completed for #{Account.current.host}",
        from: Account.current.default_friendly_email,
        to: User.current.email
    }.merge!(make_header("#{@module} Transfer Completed", Account.current.id, TRANSACTION))
  end
end
