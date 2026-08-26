module Utils
  module Sanitizer
    include Utils::Unhtml

    def sanitize_body_and_unhtml_it(item, *elements)
      elements.each do |element|
        element_html = "#{element}_html"
        if item.send(element_html) && (new_record? || item.send("#{element_html}_changed?"))
          item.send(:write_attribute,element_html,
                               Helpdesk::HtmlSanitizer.clean(item.send(element_html)))
        end
      end
      populate_content_create(item, *elements) if new_record?
    end

    def sanitize_body_hash(attributes,nested_attribute, *elements)
      elements.each do |element|
        element_html = "#{element}_html".to_sym
        element = element.to_sym
        if attributes.dig(nested_attribute, element_html)
          sanitized_element_html = Rinku.auto_link(Helpdesk::HtmlSanitizer.clean(attributes[nested_attribute][element_html]), :urls, 'rel="noreferrer"')
          attributes[nested_attribute][element_html] = modify_escape_sequences(sanitized_element_html)
          attributes[nested_attribute][element] = Helpdesk::HtmlSanitizer.plain(attributes[nested_attribute][element_html]).strip.gsub("&nbsp;", " ")
        end
      end
      attributes
    end

    # This method is used to check if input contains any xss
    def assert_val_to_be_xss_free?(val)
      RailsFullSanitizer.sanitize(val).eql?(val)
    end
  end
end
