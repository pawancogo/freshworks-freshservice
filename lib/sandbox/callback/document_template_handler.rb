# frozen_string_literal: false
module Sandbox
  module Callback
    class DocumentTemplateHandler
      include Sandbox::Constants
      include Sandbox::Utils

    def perform_pre_sync_callbacks(data, import_mapper_info)
      @data = data
      @import_mapper_info = import_mapper_info
      handle_itil_attachment
    end

    def handle_itil_attachment
      return unless DOCUMENT_ATTACHMENT_MODEL.in?(@data.keys)
      mod_data = @data[DOCUMENT_ATTACHMENT_MODEL]
      @itil_attachment_s3_obj = []
      @source_path_mapper = {} # needed to get sandbox pk of attachment post sync
      mod_data.each do |file_id, file_details|
        file_details.each do |operation, _file_data|
          @id = file_id
          send("execute_pre_attachment_#{operation}") rescue next
        end
      end
    end

    def perform_post_sync_callbacks
      @data.each do |mod, mod_data|
        mod_data.each do |_file_id, file_details|
          file_details.each do |operation, file_data|
            next if exec_doc_callback(mod, file_data, operation, _file_id).blank?
          end
        end
      end
    end

    def exec_doc_callback(mod, file_data, operation, _file_id)
      case mod
      when DOCUMENT_ATTACHMENT_MODEL
        @id = file_data[:attachable_id]
        send("execute_post_attachment_#{operation}") if @id.present?
      when DOCUMENT_TEMPLATE_MODEL
        @id = file_data[:id] || _file_id
        send("execute_post_#{operation}") if operation.eql?(:added)
      end
    rescue StandardError
      nil
    end

    def execute_pre_attachment_added
      current_account = Account.current
      begin
        Sharding.select_sandbox_shard do
          account = Account.fetch_by_id(current_account.sandbox_account_id).make_current
          attachment = account.itil_attachments.find(@id)
          source_paths(attachment)
        end
      ensure
        current_account.make_current
      end
    end

    def execute_pre_attachment_modified
    end

    def execute_pre_attachment_deleted
      attachment = Account.current.itil_attachments.find(@id)
      fetch_itil_attachment_s3(attachment)
    end

    # This callback will be used when only document template attachment is changed, else execute_post_added/modified callback will be used
    def execute_post_added
      document_template = get_document_template({
        use_mapper: true
      })
      return if document_template.blank?
      handle_post_itil_attachment(document_template)
    end

    def execute_post_attachment_added
      return if @data.dig(DOCUMENT_TEMPLATE_MODEL, @id.to_s).present?
      document_template = get_document_template
      handle_post_itil_attachment(document_template)
    end
    alias_method :execute_post_attachment_modified, :execute_post_attachment_added

    def handle_post_itil_attachment(document_template)
      return if document_template.attachment.blank?
      Rails.logger.info "DEBUG_ATTACHMENT_MISSING_IN_S3::: #{document_template.inspect}, @source_path_mapper: #{@source_path_mapper.inspect}"
      source_path = @source_path_mapper&.dig(@id.to_i)
      document_template.attachment.copy_attachment_to_s3_sandbox(source_path)
    end

    def execute_post_attachment_deleted
      Rails.logger.debug "ATTACHMENT_CONVERSION_ID :: #{@itil_attachment_s3_obj} "
      return if @itil_attachment_s3_obj.blank?
      @itil_attachment_s3_obj.each do |object|
        object.delete
      end
    end

    def source_paths(attachment)
      @source_path_mapper[attachment.attachable_id] = {}
      attachment.content_types.each do |style|
        @source_path_mapper[attachment.attachable_id][style] = attachment.content.path(style)
      end
    end

    def fetch_itil_attachment_s3(attachment)
      prefix = Account.current.is_sandbox? ? "sandbox/#{attachment.reverse_attachment_id}/" : "#{attachment.reverse_attachment_id}/"
      objects = CloudAdapter::Storage.find_with_prefix(prefix, S3_CONFIG[:itil_bucket])
      objects.each do |object|
        @itil_attachment_s3_obj << object if object.key.include?(attachment.content_file_name)
      end
    end

    def scoper
      Account.current.document_templates
    end

    def get_document_template(args = {})
      id = @id
      id = @import_mapper_info[:DocumentTemplate][id.to_i] if args[:use_mapper]
      scoper.find_by(id: id)
    end
    end
  end
end
