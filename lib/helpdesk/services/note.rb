module Helpdesk
  module Services
    module Note
      include ::Utils::Sanitizer

      def save_note
        build_note_and_sanitize
        self.save
      end

      def save_note!
        build_note_and_sanitize
        self.save!
      end

      def update_note_attributes(attributes)
        attributes = sanitize_body_hash(attributes,:note_body_attributes,"body","full_text") if(attributes)
        self.updated_at = Time.zone.now
        self.update(attributes)
      end

      def build_note_and_sanitize
        build_note_body unless note_body
        if note_body
          self.load_full_text
          set_quoted_text_flag
          sanitize_body_and_unhtml_it(note_body,"body","full_text")
        end
      end

      # Used by API v2
      def assign_element_html(note_body_attributes, *elements)
        elements.each do |element|
          element_html = "#{element}_html".to_sym
          if note_body_attributes[element] && note_body_attributes[element_html].blank?
            formatted_text = body_html_with_formatting(CGI.escapeHTML(note_body_attributes[element])) 
            note_body_attributes[element_html] = body_html_with_tags_renamed(formatted_text)
          end
        end
      end

    end
  end
end
