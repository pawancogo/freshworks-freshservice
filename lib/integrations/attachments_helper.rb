# frozen_string_literal: true
module Integrations::AttachmentsHelper
  INLINE_IMAGE_REGEX = %r{(<img([\w\W]+?)[\/]?>)}
  IMAGE_REGEX_PATTERN = /!(.+\.(jpg|jpeg|png|gif|tif|tiff|wav|mp3|mp4).*)!/i
  DOCUMENT_REGEX_PATTERN = /\[\^(.+\.(pdf|ppt|pptx|ppsx|pps|csv|zip|txt|doc|docx|xls|xlsx).*)\]/i
  SPL_CHARS_MAP = { '&amp;' => '&', '&lt;' => '<', '&gt;' => '>' }
  SPL_CHARS_REGEX = /&amp;|&lt;|&gt;/
  INLINE_IMAGE_REGEX_TIMEOUT = 5

  def resolve_inline_attachments(text)
    @inline_attachment_ids = []
    inline_image_array = get_all_inline_images(text)
    inline_image_array.each do |image|
      attachment_name = get_image_name(image)
      next unless attachment_type_allowed?(attachment_name)
      text = modify_inline_text(text, image, attachment_name)
    end
    text = ActionView::Base.full_sanitizer.sanitize(text)
    return text unless text.match?(SPL_CHARS_REGEX)
    decode_spl_chars(text)
  end

  def attachments_processor(data_hash, to_entity, jira_comment)
    issue_id = data_hash.dig(:input, 'jira_issue', 'issue', 'id')
    return unless issue_id.present?
    file_names = parse_jira_comment_for_attachments(jira_comment)
    add_attachments_to_notes(issue_id, file_names, to_entity) if file_names.present?
  end

  def update_note_content(body)
    body = body.gsub(IMAGE_REGEX_PATTERN, '')
    body.gsub(DOCUMENT_REGEX_PATTERN, '')
  end

  private

  def get_all_inline_images(text)
    image_array = []
    begin
      Timeout.timeout(INLINE_IMAGE_REGEX_TIMEOUT) do
        image_array = text.scan(INLINE_IMAGE_REGEX).map(&:first)
      end
    rescue Timeout::Error
      Rails.logger.error "Timed out while scanning text for inline images- #{text}, so returning empty array."
    end
    image_array
  end

  def get_image_name(image_tag)
    begin
      doc = Nokogiri::HTML(image_tag)
      attachment_id = doc.at_css('img')['data-id']
      return nil if attachment_id.nil?
      @inline_attachment_ids << attachment_id.to_i
      return Account.current.attachments.select(:content_file_name).find(attachment_id).content_file_name
    rescue
      # Incase the image is removed, we're logging it and moving on to the next image
      Rails.logger.error("Invalid Inline Attachment/Attachment Removed : #{attachment_id}")
    end
    return nil
  end

  def attachment_type_allowed?(attachment_name)
    return !attachment_name.nil? # Can be overridden if integration doesn't support any files in future
  end

  def modify_inline_text(text, image, attachment_name)
    # This method must be overriden by integrations depending on how they want to handle inline text
    text
  end

  def parse_jira_comment_for_attachments(jira_comment)
    file_name_list = []
    begin
      file_name_list = parse_image_types(jira_comment)
      file_name_list << parse_doc_types(jira_comment)
      file_name_list.flatten
    rescue
      Rails.logger.debug("Parsing jira_comment failed for Account : #{Account.current.id} with comment : #{jira_comment}")
      file_name_list.flatten
    end
  end

  def parse_image_types(jira_comment)
    file_name_list = jira_comment.scan(IMAGE_REGEX_PATTERN).map(&:first)
    file_name_list.each_with_object([]) do |string, resp|
      resp << string.split('|').first
    end
  end

  def parse_doc_types(jira_comment)
    jira_comment.scan(DOCUMENT_REGEX_PATTERN).map(&:first)
  end

  def add_attachments_to_notes(issue_id = nil, file_names = [], to_entity)
    attachments = @jira_issue.get_issue_attachments(issue_id, file_names) || []
    attachments.each { |file| to_entity.attachments.build(file) }
  end

  def decode_spl_chars(text)
    text.gsub(SPL_CHARS_REGEX, SPL_CHARS_MAP)
  end
end
