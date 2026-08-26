module Helpdesk
  module Utils
    module Attachment
      include EmailServRequest::Validator
      include Itil::ServiceAuth

      class ExtensionError < StandardError; end

      def create_attachment_from_params(parent,attachment_params,attachment_info,default_name, options = {})
        filename = attachment_params[:content].original_filename rescue nil
        raise ExtensionError, "Invalid attachment extension - #{filename}" if Account.current.whitelisted_attachment_extensions? && !valid_attachment_extension?(filename)

        created_attachment = parent.attachments.build(attachment_params, options)
        if attachment_info
          attachment_name = utf8_name(attachment_info["filename"],default_name)
          if attachment_name
            created_attachment.content.instance_write(:file_name, attachment_name)
            created_attachment.content_file_name = attachment_name
          end
        end
        created_attachment
      end

      def utf8_name(name, user_readable_name)
        unless name.nil?
          name = sanitize_attachment_name(name)
          name.blank?  ? user_readable_name : name
        end
      end

      def attachment_has_virus?
        return false if skip_virus_detection
        content_path = content && content.queued_for_write && content.queued_for_write[:original] && content.queued_for_write[:original].path
        if content_path
          files = {}
          files[content_file_name] = Faraday::UploadIO.new(content_path, content.content_type)
          results = is_attachment_has_virus?(files)
          is_virus = false 
          results.each { |file|
            if file['Result'].eql?(VIRUS_FOUND)
              is_virus = true
              break
            elsif file['Result'].eql?(NOT_PROCESSED)
              Rails.logger.tagged(:SCAN) { Rails.logger.info("#{content_file_name} : #{content.content_type}") }
            end
          }
        end
        is_virus
      end

      def valid_attachment_extension?(filename = content_file_name)
        return true if defined?(skip_file_type_validation) && skip_file_type_validation
        allowed_extensions = Account.current.whitelisted_attachment_extensions
        ext = File.extname(filename.to_s).downcase
        allowed_extensions.blank? || (ext.empty? && Account.current.allow_empty_extension?) || allowed_extensions.include?(ext)
      end

      def get_inline_attachments_meta(content)
        att_hash = []
        attachment_domain = "attachment.#{AppConfig[:base_domain][Rails.env]}"
        newrelic_begin_rescue do
          Nokogiri::HTML(content).xpath('//img[@src]').each do |inline|
            src = inline['src']
            token = fetch_token_from_src(src, attachment_domain)
            next unless token
            payload = JSON.parse(jwt_decode64(token.split('.')[1]), symbolize_names: true) rescue nil
            next unless payload
            att_hash << {
              attachment_id: payload[:id],
              url: src,
              store_type: payload[:type]
            }
          end
        end
        att_hash
      end

      private
      def sanitize_attachment_name(name)
        name.encode('UTF-8', invalid: :replace, replace: '')
      end

      def fetch_token_from_src(src, attachment_domain)
        return unless src.include?(attachment_domain) && src.match?(/\btoken=/)
        uri = URI::parse(src)
        CGI.parse(uri.query.to_s)['token'].first
      end
    end
  end
end