module Utils
  module Unhtml
    SKIP_NOT_GIVEN = %w(Helpdesk::TicketBody Itil::ProblemBody Itil::ChangeBody Itil::ReleaseBody Itil::Product Itil::ChangeAnalysisPlan Itil::ChangeReason Itil::ChangeImpact Itil::ChangePlan Itil::BackoutPlan)

    def populate_content_create(item,*elements)
      elements.flatten!
      elements.each do |body|
        if item.send(:read_attribute,body).blank? && !item.send(:read_attribute , "#{body}_html").blank?
          desc_txt = Helpdesk::HtmlSanitizer.plain(item.send(:read_attribute, "#{body}_html")).strip.gsub("&nbsp;", " ")
          item.send(:write_attribute, body, desc_txt)
        elsif item.send(:read_attribute , "#{body}_html").blank? && !item.send(:read_attribute,body).blank?
          item.send(:write_attribute , "#{body}_html",  body_html_with_formatting(CGI.escapeHTML(item.send(:read_attribute,body))))
        elsif item.send(:read_attribute,body).blank? && item.send(:read_attribute , "#{body}_html").blank?
          next if SKIP_NOT_GIVEN.include?(item.class.to_s) # && body == "description" #do not update description/html to "Not given.." for ticket, problem, change, release
          item.send(:write_attribute , "#{body}_html", I18n.t('not_given'))
          item.send(:write_attribute , body,I18n.t('not_given'))
        end
        item.send(:write_attribute, "#{body}_html", modify_escape_sequences(item.send(:read_attribute, "#{body}_html")))
        text = Nokogiri::HTML(item.send(:read_attribute,"#{body}_html"))
        unless text.at_css("body").blank?
          text.xpath("//del").each { |div|  div.name= "span";}
          text.xpath("//p").each { |div|  div.name= "div";}
          item.send(:write_attribute , "#{body}_html", Rinku.auto_link(text.at_css("body").inner_html, :urls, 'rel="noreferrer"'))
        end
      end
    end

    def body_html_with_formatting(body)
      body_html = Rinku.auto_link(body, :all, 'rel="noreferrer"') { |text| truncate(text, :length => 100) }
      textilized = RedCloth.new(body_html.gsub(/\n/, '<br />'), [ :hard_breaks ])
      textilized.hard_breaks = true if textilized.respond_to?("hard_breaks=")
      white_list(textilized.to_html)
    end

    def body_html_with_tags_renamed(html_string, is_link_attr = nil)
      html_doc = Nokogiri::HTML(html_string)
      unless html_doc.at_css("body").blank?
        html_doc.xpath("//del").each { |div|  div.name= "span";}
        html_doc.xpath("//p").each { |div|  div.name= "div";}
      end
      link_attr = 'rel="noreferrer"' if is_link_attr
      Rinku.auto_link(html_doc.at_css("body").inner_html, :urls, link_attr)
    end

    # This method takes input as string containing encoded HTML values and unescapes it to return plain string.
    # If the input is not string, the value gets returned as it is without processing.
    # unesacpe_html_string_for("test &amp; hack") # =>  "test & hack"
    # unesacpe_html_string_for(1234) # =>  1234
    def unesacpe_html_string_for(given_input)
      return CGI.unescapeHTML(given_input) if given_input.kind_of?(String)
      given_input
    end

    def modify_escape_sequences(value)
      Account.current.transform_description_line_break? ? value.gsub(/[\n\t]/, "\n" => '<br>', "\t" => '&nbsp;&nbsp;') : value
    end
  end
end
