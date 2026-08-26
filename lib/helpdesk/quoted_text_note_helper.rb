# frozen_string_literal: true
module Helpdesk::QuotedTextNoteHelper
  def quoted_text_html
    return unless quoted_text_flag || forward_quote?
    html_content = extract_quote_from_note
    %(<div class="freshdesk_quote">
          #{html_content}
      </div>)
  end

  private

  def forward_quote?
    return false unless fwd_email?
    doc = Nokogiri::HTML(full_text_html)
    doc.css('div.freshdesk_quote').present?
  end

  def extract_quote_from_note
    return if full_text_html.blank?
    doc = Nokogiri::HTML(full_text_html)
    doc_fd_css = doc.css('div.freshdesk_quote')
    unless doc_fd_css.blank?
      # will show last 4/6 conversations
      # quoted_text_conv_count returns 3/5
      remove_prev_quote = doc_fd_css.xpath('//div/child::*[1][name()="blockquote"]')[Helpdesk::Note.quoted_text_conv_count + 1]
      remove_prev_quote.remove unless remove_prev_quote.blank?
      return doc_fd_css.at_css('blockquote')&.inner_html
    end
    doc.at_css('blockquote')&.inner_html
  end

  def user_details_template
    note_user = user.customer? ? user : { 'name' => notable.reply_name, 'email' => notable.reply_email }
    %( #{h(note_user['name'])} &lt;#{h(note_user['email'])}&gt; )
  end

  def formated_date(date_time, options = {})
    return '--' if date_time.nil?
    default_options = {
      format: :short_day_with_time,
      include_year: false,
      translate: true
    }
    options = default_options.merge(options)
    time_format = Account.current.date_type(options[:format])
    unless options[:include_year]
      time_format = time_format.gsub(/,\s.\b[%Yy]\b/, '') if date_time.year == Time.now.year
    end
    options[:translate] ? (I18n.l date_time, format: time_format) : (date_time.strftime(time_format))
  end
end
