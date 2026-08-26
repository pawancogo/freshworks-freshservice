module Itil::NoteActions

	include ParserUtil

	def conversation_info(note)
    return "" if note.to_emails.blank?
    t("conv_contacts_info", :conv_type_msg => t("notified_to"), 
      :to_emails => parse_to_comma_sep_emails(note.to_emails),
      :cc_emails_key => cc_conversation_info(note),
      :bcc_emails_key => "")
  end

  def conversation_popover_details(note)
    return "" if note.to_emails.blank?
    conv_details = t("conv_contacts_info_pop", :conv_type_msg => t("to"), 
      :to_emails => parse_to_comma_sep_emails(note.to_emails).split(",").join(",<br />"),
      :cc_emails_key => note.cc_emails.blank? ? "" : t("cc_emails_key_pop", 
      :cc_emails => parse_to_comma_sep_emails(note.cc_emails).split(",").join(",<br />")),
      :bcc_emails_key => "")
    content_tag :div, conv_details, :class => "email-details"
  end

  private

    def cc_conversation_info(note)
      return "" if note.cc_emails_hash[:cc_emails].blank? && note.cc_emails_hash[:dropped_cc_emails].blank?
      cc_emails_helper = CcViewHelper.new(nil, note.cc_emails_hash[:cc_emails], note.cc_emails_hash[:dropped_cc_emails])
      cc_emails_string = cc_emails_helper.cc_agent_inline_content
      t("cc_emails_key", :cc_emails => cc_emails_string)
    end

end