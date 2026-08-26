class Sandbox::Callback::CatalogItemHandler
  include Sandbox::Constants
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @data = data
    @import_mapper_info = import_mapper_info
    handle_itil_attachment if Account.current.catalog_item_icon_sb?
  end


  def perform_post_sync_callbacks
    @data.each do |mod, mod_data|
      if mod.eql?(CATALOG_ITEM_MODEL)
        mod_data.each do |file_id, file_details|
          file_details.each do |operation, file_data|
            @id = file_data[:id] || (file_data[:prod_data].present? && file_data[:prod_data][:id])
            @operation = operation
            send("execute_post_#{operation}") rescue next
          end
        end
      elsif mod.eql?(ITIL_ATTACHMENT_MODEL) && Account.current.catalog_item_icon_sb?
        mod_data.each do |_file_id, file_details|
          file_details.each do |operation, file_data|
            @id = file_data[:attachable_id]
            next if @id.blank?
            send("execute_post_attachment_#{operation}") rescue next
          end
        end
      end
    end
  end

  def perform_post_transaction_callbacks
    @data.each do |mod, _mod_data|
      if mod.eql?(CATALOG_ITEM_MODEL)
        catalog_item = Account.current.catalog_items.find_by(id: @import_mapper_info&.dig(CATALOG_ITEM_MODEL.to_sym, @id).presence || @id)
        return unless catalog_item
        if @operation == OPERATION_ADDED
          model_changes = @added_catalog_item.instance_variable_get(:@model_changes)
        elsif @operation == OPERATION_MODIFIED
          model_changes = @modified_catalog_item.instance_variable_get(:@model_changes)
        end
        catalog_item.instance_variable_set(:@model_changes, model_changes)
        catalog_item.trigger_sb_central_changes
      end
    end
  end

  
  private

  def execute_post_added
    catalog_item = get_catalog_item({
      use_mapper: true
    })
    catalog_item&.trigger_post_addition_callbacks
    @added_catalog_item = catalog_item
    return unless catalog_item.present? && Account.current.catalog_item_icon_sb?
    handle_post_itil_attachment(catalog_item)
  end

  def execute_post_modified
    catalog_item = get_catalog_item
    catalog_item&.trigger_post_modification_callbacks
    @modified_catalog_item = catalog_item
    return unless catalog_item.present? && Account.current.catalog_item_icon_sb?
    handle_post_itil_attachment(catalog_item)
  end

  def execute_post_deleted
    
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

  # This callback will be used when only catalog icon is changed, else execute_post_added/modified callback will be used
  def execute_post_attachment_added
    return if @data.dig(CATALOG_ITEM_MODEL, @id.to_s).present?
    catalog_item = get_catalog_item
    handle_post_itil_attachment(catalog_item)
  end
  alias_method :execute_post_attachment_modified, :execute_post_attachment_added

  def execute_post_attachment_deleted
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

  def handle_itil_attachment
    return unless ITIL_ATTACHMENT_MODEL.in?(@data.keys)
    mod_data = @data[ITIL_ATTACHMENT_MODEL]
    @itil_attachment_s3_obj = []
    @source_path_mapper = {} # needed to get sandbox pk of icon post sync
    mod_data.each do |file_id, file_details|
      file_details.each do |operation, _file_data|
        @id = file_id
        send("execute_pre_attachment_#{operation}") rescue next
      end
    end
  end

  def handle_post_itil_attachment(catalog_item)
    return if catalog_item.icon.blank?
    Rails.logger.info "DEBUG_ICON_MISSING_IN_S3::: #{catalog_item.inspect}, @source_path_mapper: #{@source_path_mapper.inspect}"
    source_path = @source_path_mapper&.dig(@id.to_i)
    catalog_item.icon.copy_attachment_to_s3_sandbox(source_path)
  end

  def fetch_itil_attachment_s3(attachment)
    prefix = (Account.current.is_sandbox? && Account.current.catalog_item_icon_sb?) ? "sandbox/#{attachment.reverse_attachment_id}/" : "#{attachment.reverse_attachment_id}/"
    objects = CloudAdapter::Storage.find_with_prefix(prefix, S3_CONFIG[:itil_bucket])
    objects.each do |object|
      @itil_attachment_s3_obj << object if object.key.include?(attachment.content_file_name)
    end
  end

  def scoper
    Account.current.catalog_items
  end

  def get_catalog_item args={}
    id = @id
    id = @import_mapper_info[:"Catalog::Item"][id] if args[:use_mapper]
    scoper.find_by(id: id)
  end

end
