# frozen_string_literal: true
require "mini_magick"

module Helpdesk
  module PrivateInlineAttachments
    # This method will check if compressed image is already present in S3 if yes it will attach that image inline in mail
    # If compressed image is not present in S3 we will create a compressed image and attch it to mail and push to S3
    # And also we will iterate all img tags with compressed image and add anchor tag with original image url
    def process_compressed_image(body)
      OpenTelemetry.tracer_provider.tracer.in_span("private_inline_attach_compress") do
        begin
          Timeout.timeout(get_timeout_email) do
            html_part = Nokogiri::HTML(body)
            html_part.xpath('//img').each do |inline|
              attachment_id = inline.get_attribute('data-id') || inline.get_attribute('data-fileid')
              src = inline.get_attribute('src')
              next if attachment_id.nil? || src.nil? || !src.include?("cid")
              attachment = Account.current.send(:attachments).find_by(id: attachment_id)
              if attachment
                compressed_path = "data/helpdesk/attachments/#{Rails.env}/#{attachment_id}/compressed/#{attachment.content_file_name}"
                unique_file_name = "#{File.basename(attachment.content_file_name, ".*" )}_#{attachment_id}#{File.extname(attachment.content_file_name)}"
                if CloudAdapter::Storage.exists?(compressed_path, S3_CONFIG[:bucket])
                  attachments.inline["#{unique_file_name}"] = CloudAdapter::Storage.read(compressed_path, S3_CONFIG[:bucket])
                else
                  s3_file_path = Helpdesk::Attachment.s3_path(attachment_id, attachment.content_file_name)
                  img_file = CloudAdapter::Storage.read(s3_file_path, S3_CONFIG[:bucket])
                  tmp_folder_path = "./tmp/#{attachment_id}/original/"
                  FileUtils.mkdir_p tmp_folder_path
                  File.open("#{tmp_folder_path}#{attachment.content_file_name}", "wb") do |file|
                    file.write(img_file)
                  end
                  image = MiniMagick::Image.new("#{tmp_folder_path}#{attachment.content_file_name}")
                  image.resize "200x133>"
                  write_options = { content_type: attachment.content_content_type, acl: "private".freeze }
                  CloudAdapter::Storage.store(compressed_path, File.read("#{tmp_folder_path}#{attachment.content_file_name}"), S3_CONFIG[:bucket], write_options)
                  attachments.inline["#{unique_file_name}"] = File.read("#{tmp_folder_path}#{attachment.content_file_name}")
                  FileUtils.rm_rf "./tmp/#{attachment_id}"
                end
                inline.set_attribute("src", "#{attachments.inline["#{unique_file_name}"].url}")
                div = inline.parent
                div << "<a href=\"#{attachment.inline_url}\" data-id=\"#{attachment_id}\"></a>"
                div.at("//a[@data-id='#{attachment_id}']").add_child(inline)
              end
            end
            return html_part.to_html
          end
        rescue Timeout::Error => e # When timeout exception happens we will be returning the original body without compression
          Rails.logger.info "Timed out for Attaching compresed image cid in email body"
          NewRelic::Agent.notice_error(e)
          return body
        rescue => e
          Rails.logger.info "Error occured during compress private inline images"
          NewRelic::Agent.notice_error(e)
          return body
        end
      end
    end

    # This method will attach the original image from S3 as inline in mail
    def update_text(html)
      OpenTelemetry.tracer_provider.tracer.in_span("private_inline_add_content_id") do
        begin
          Timeout.timeout(get_timeout_email) do
            html_part = Nokogiri::HTML(html)
            html_part.xpath('//img').each do |inline|
              attachment_id = inline.get_attribute('data-id') || inline.get_attribute('data-fileid')
              src = inline.get_attribute('src')
              next if attachment_id.nil? || src.nil? || !src.include?("/inline/attachment")
              attachment = Account.current.send(:attachments).find_by(id: attachment_id)
              if attachment
                file_name = "#{File.basename(attachment.content_file_name, ".*" )}_#{attachment_id}#{File.extname(attachment.content_file_name)}"
                s3_file_path = Helpdesk::Attachment.s3_path(attachment_id, attachment.content_file_name)
                attachments.inline["#{file_name}"] = CloudAdapter::Storage.read(s3_file_path, S3_CONFIG[:bucket])
                inline.set_attribute("src", "#{attachments.inline["#{file_name}"].url}")
              end
            end
            return html_part.to_html
          end
        rescue Timeout::Error => e # When timeout exception happens we will be returning the original body
          Rails.logger.info "Timed out for Attaching original image cid in email body"
          NewRelic::Agent.notice_error(e)
          return html
        rescue => e
          Rails.logger.info "Error occured during attaching images as content id"
          NewRelic::Agent.notice_error(e)
          return html
        end
      end
    end

    private

    def get_timeout_email
      MemoizeUntil.hour(:private_inline_attachment_timeout) do
        ($redis_others.get(Redis::RedisKeys::PRIVATE_INLINE_EMAIL_TIMEOUT) || "200" ).to_i
      end
    end
  end
end
