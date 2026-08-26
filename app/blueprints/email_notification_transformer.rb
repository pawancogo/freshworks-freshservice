# frozen_string_literal: true
class EmailNotificationTransformer < Blueprinter::Transformer
  include Helpdesk::Utils::Attachment

  def transform(result_hash, object, options = {})
    content = object.is_a?(DynamicNotificationTemplate) ? object.description : object.body(options[:agent_notification])
    attachments_meta = get_inline_attachments_meta(content)
    result_hash[:inline_images] = attachments_meta.each_with_object({}) do |meta, result|
      attachment = Account.current.attachments.find_by(id: meta[:attachment_id])
      next unless attachment
      result[meta[:url]] = Helpdesk::AttachmentBlueprint.render_as_hash(attachment, view: :inline_export)
    end
  end
end
