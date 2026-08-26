module Helpdesk
  module Services
    module Ticket
      include Helpdesk::Services::ProcessSave
      include ::Utils::Sanitizer

      def save_ticket
        process_save do
          build_ticket_and_sanitize if self.description_changed 
          self.save
        end
      end

      def save_ticket!
        process_save do
          build_ticket_and_sanitize if self.description_changed
          self.save!
        end
      end

      def update_ticket_attributes(attributes)
        begin
          build_ticket_and_sanitize if description_changed
          attributes = sanitize_body_hash(attributes,:ticket_body_attributes,"description") if(attributes)
          sanitize_ticket_summary(attributes) if attributes[:summary]
          attributes.delete(:freddy_message_id) if attributes[:freddy_message_id]
          sanitize_body_hash(attributes, :resolution_notes_attributes, "notes") if(attributes['resolution_notes_attributes'])
          self.update(attributes)
        rescue => e
          if e.message.include?("Flexifield alias:")
            field_name = e.message.match(/Flexifield alias: (\S+) .*/)[1]
            self.errors.add(:base, t('flexifield_not_found') % {field_name: field_name})
          else
            self.errors.add(:base, t('error_update_ticket_properties'))
          end
          Rails.logger.error("Exception while updating ticket attributes for account #{account_id} - #{e.inspect} - Backtrace - #{e.backtrace[0..10]}")
          false
        end
      end

      def build_ticket_and_sanitize
        build_ticket_body unless ticket_body
        sanitize_body_and_unhtml_it(ticket_body,"description") if ticket_body
        sanitize_body_and_unhtml_it(resolution_notes, 'notes') if resolution_notes
      end
      
      # Used by API v2
      def assign_description_html(ticket_body_attributes) # dummy method (pass by value)
        if ticket_body_attributes["description"] && ticket_body_attributes["description_html"].blank?
          formatted_text = body_html_with_formatting(CGI.escapeHTML(ticket_body_attributes["description"])) 
          ticket_body_attributes["description_html"] = body_html_with_tags_renamed(formatted_text)
        end
      end

      private

      def sanitize_ticket_summary(attributes)
        attributes[:summary] = Helpdesk::HtmlSanitizer.clean(attributes[:summary][0...ApiConstants::MAX_LENGTH_TEXT])
      end
    end
  end
end
