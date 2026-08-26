# frozen_string_literal: true
class MultiLingualMailer < ApplicationMailer
  include EmailHelper
  layout 'email_font'

  def send_mail(options)
    set_email_config
    headers = build_headers(options)
    template = select_template(options[:type])
    return unless template

    @user = options[:user]
    @url = options[:url]
    @language = options[:language]
    @file_path = options[:file_path]

    add_attachment if @file_path

    I18n.with_locale(current_language) do
      mail(headers) do |format|
        format.html { render template, formats: [:html] }
      end
    end
  end

  private

  def build_headers(options)
    {
      to: options[:user].email,
      from: Account.current.default_friendly_email,
      subject: options[:subject] || formatted_subject(options),
      sent_on: Time.zone.now,
      'Auto-Submitted': 'auto-generated',
      'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply'
    }.merge(dynamic_header_options(options))
  end

  def formatted_subject(options)
    case options[:type]
    when :download
      I18n.t('multi_lingual.email.download.subject')
    when :upload
      I18n.t('multi_lingual.email.upload.subject', language: options[:language])
    end
  end

  def dynamic_header_options(options)
    case options[:type]
    when :upload_failure
      make_header('Translation Upload Failure', Account.current.id, TRANSACTION)
    when :upload
      make_header('Translation Upload', Account.current.id, TRANSACTION)
    when :download
      make_header('Translation Download', Account.current.id, TRANSACTION)
    else
      {}
    end
  end

  def select_template(type)
    case type
    when :upload_failure
      'upload_failure'
    when :upload
      'translation_upload'
    when :download
      'translation_download'
    end
  end

  def add_attachment
    attachments['failed_strings'] = {
      mime_type: 'text/csv',
      content: File.read(@file_path, mode: 'rb')
    }
  end

  def current_language
    @user.language || Account.current.language || I18n.default_locale
  end
end
