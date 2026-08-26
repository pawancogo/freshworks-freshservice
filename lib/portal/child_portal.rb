# frozen_string_literal: true

class Portal::ChildPortal
  def initialize(portal: , params: )
    @portal = portal
    @params = params.slice(:name, :linkback_url, :contact_info)
    @logo_url = params[:logo_url]
  end

  def update
    @portal.update(@params.merge(logo_attributes))
  end

  private

  def logo_attributes
    attachment_content ? { logo_attributes: { content: attachment_content } } : {}
  end

  def attachment_content
    return if token.blank?
    @_attachment ||= begin
      Helpdesk::Attachment.find_by(id: Helpdesk::Attachment.decode_token(token)[:id])&.content
    end
  end

  def token
    return unless @logo_url
    @_token ||= @logo_url.partition('token=').last
  end
end
