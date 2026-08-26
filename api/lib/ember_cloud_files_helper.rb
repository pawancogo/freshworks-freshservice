# frozen_string_literal: true

module EmberCloudFilesHelper
  include CloudFilesHelper
  #overriding attachment processing methods from cloud_files_helper.rb for Ember
  private

  # If model is passed, attachment would be linked with that model instead of @item.
  # model would be child association models i.e., default and custom planning fields.
  def associate_attachments(attachments, shared = false, model = @item)
    attachments.each do |key|
      attachment = Account.current.attachments.standalone.find(key) rescue nil
      link_attachment(attachment, model)
      model.shared_attachments.build(attachment: attachment) if shared
    end
  end

  def associate_shared_attachments(attachments)
    attachments.each do |key|
      attachment = Account.current.attachments.find(key) rescue nil
      shared_attachment = attachment.shared_attachments.standalone.first rescue nil
      if shared_attachment && shared_attachment.shared_attachable_id.nil?
        @item.shared_attachments << shared_attachment
      else
        @item.shared_attachments.build(attachment: attachment)
      end
    end
  end

  def decode_url(attachment)
    attachment['attachment_url']
  end

  def decode_attachment(attachment)
    attachment #JSON decode is not necessary for attachments coming from ember
  end
end
