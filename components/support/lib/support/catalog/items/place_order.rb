# frozen_string_literal: true
module Support::Catalog::Items::PlaceOrder
  include Catalog::RequestedItemCommonMethods
  include CloudFilesHelper
  include Search::UserSearch
  include Freshdesk::IntegrationMethods
  include Ticket::ItamLookupFieldsLoader

  private

  def order_placed
    build_service_request
    return false if @service_request.errors.present?
    if save_service_request
      enqueue_child_creation if @item.create_child && params[:requested_item_values].present?
      cc_emails = @service_request.cc_email[:cc_emails]
      Helpdesk::TicketNotifier.send_with_sidekiq(:send_cc_email, @service_request , {cc_emails: cc_emails}) unless cc_emails.blank?
    end
    add_sr_association_errors
    @service_request.errors.full_messages.blank?
  end

  def save_service_request
    begin
      sr_tkt_saved = ActiveRecord::Base.transaction do
        # do not remove transaction
        raise ActiveRecord::Rollback unless @service_request.save_ticket
        reference_fs_ticket if current_account.freshdesk_linked? && params[:fd_ticket_id].present?
        Current.parent_tkt_id = @service_request.id if @item.create_child && params[:requested_item_values].present?
        true
      end
    ensure
      Current.parent_tkt_id = nil
      sr_tkt_saved
    end
  end

  def construct_ticket_hash
    ticket_hash = build_hash(@requester || current_user, requested_for, subject)
    ticket_hash.merge!(::Ticket::BodyAttributes.construct(params)) if current_account.service_request_description?
    ticket_hash.merge!(source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone]) if created_by_agent_or_through_mobileapp?
    ticket_hash.merge!(workspace_id: @item.workspace_id)
    ticket_hash[:workspace_id] = params[:workspace_id] if WorkspaceStrategies::Helpers::ServiceCatalog.fetch('workspace_id_from_param?')
    if (portal = Portal.current) && !portal.main_portal
      ticket_hash[:department_id] = portal.department_id
    end
    ticket_hash
  end

  # This ticket hash is used for BR input alone. It does not create a user in DB, but creates just an instance to be given to BR for exectuion.
  def construct_ticket_hash_for_br
    ticket_hash = build_hash(@requester || current_user, requested_for_br, subject_for_br)
    ticket_hash.merge!(::Ticket::BodyAttributes.construct(params)) if current_account.service_request_description?
    ticket_hash.merge!(source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone]) if created_by_agent_or_through_mobileapp_br?
    ticket_hash.merge!(workspace_id: @item.workspace_id)
    ticket_hash
  end

  def created_by_agent_or_through_mobileapp?
    (current_user.agent? && requested_for && (requested_for.email != current_user.email)) || (defined?(is_native_mobile?) && is_native_mobile?)
  end

  # This method is used for BR input alone. It uses requested_for_br which does not create a user in DB, but creates just an instance to be given to BR for exectuion.
  def created_by_agent_or_through_mobileapp_br?
    (current_user.agent? && requested_for_br && (requested_for_br.email != current_user.email)) || (defined?(is_native_mobile?) && is_native_mobile?)
  end

  def requested_for
    @_requested_for ||= begin
      if params[:requested_for_id].present?
        current_account.users.find_by(id: params[:requested_for_id])
      else
        User.get_user_with_email(params[:requested_for], false, params[:workspace_id])
      end
    end
  end

  # This is used for BR input alone. It does not create a user in DB, but creates just an instance to be given to BR for exectuion.
  def requested_for_br
    if params[:requested_for_id].present?
      current_account.users.find_by(id: params[:requested_for_id])
    else
      User.get_user_with_email(params[:requested_for], true, params[:workspace_id])
    end
  end

  def subject
    (api_v2? && !Current.private_api? && params[:subject].presence) ? params[:subject] : construct_ticket_subject(@requester || current_user, requested_for, @item, params[:requested_item_values]["#{@item.display_id}"])
  end

  # This is used for BR input alone. It uses requested_for_br which does not create a user in DB, but creates just an instance to be given to BR for exectuion.
  def subject_for_br
    (api_v2? && !Current.private_api? && params[:subject].presence) ? params[:subject] : construct_ticket_subject(@requester || current_user, requested_for_br, @item, params[:requested_item_values]["#{@item.display_id}"])
  end

  def build_service_request
    @service_request = current_account.service_requests.build(construct_ticket_hash)
    if current_account.freshdesk_linked? && params[:fd_ticket_id].present?
      validator = Ticket::Freshdesk::TicketValidation.new(params.slice('fd_ticket_id'), @service_request, true)
      @service_request.errors.add(:fd_ticket_id, ErrorConstants::ERROR_MESSAGES[:invalid_freshdesk_ticket]) && return unless validator.valid?(:create)
      associate_fd_ticket
    end
    add_cc_emails if current_user.agent? || @item.cc_enabled?
    return unless validate_cc_emails(@service_request[:cc_email][:cc_emails], @service_request)
    handle_attachments if mobile_request? || !Account.current.itsm_sr_item_attachment?
    requested_item_values = @item.create_child ? (store_requested_items_values && [params[:requested_item_values].delete(@item.display_id.to_s)]) : params[:requested_item_values].values
    requested_item_values.each do |values|
      is_parent = @item.id.eql?(values[:item]&.id || values[:item_id].to_i)
      next unless is_parent || values[:selected]
      item = is_parent ? @item : (values[:item] || current_account.catalog_items.find_by(id: values[:item_id].to_i))
      validate_lookup_field_params(item, values)
      catalog_requested_item = @service_request.build_requested_catalog_items(@item, values, is_parent)
      handle_requested_item_attachments(catalog_requested_item)
    end
  end

  def handle_attachments
    return if @service_request.blank? || !@item.is_attachment_visible?
    return build_attachment_for_api if api_v2? # agent portal
    (support_v2? && !mobile_request?) ? build_attachment_for_api : process_attachments # mobile and web of support v2 have different request payloads
  end

  def handle_requested_item_attachments(catalog_requested_item)
    return unless Account.current.itsm_sr_item_attachment?
    return if mobile_request? # attachment in requested item feature won't be supported in mobile
    item = catalog_requested_item.item
    return unless item.is_attachment_visible?
    attachments, cloud_attachments = attachment_from_params.attachments, attachment_from_params.cloud_attachments
    build_normal_files_attachments(catalog_requested_item, attachments[item.display_id]) if attachments[item.display_id].present?
    build_cloud_files_attachments(catalog_requested_item, cloud_attachments[item.display_id]) if cloud_attachments[item.display_id].present?
  end

  def api_v2?
    # Initially we had the concerned controller named as Catalog::ApiRequestItemsController but after ticket component we renamed it to Ticket::RequestItemsController.
    # The initial check was params.key?('api_request_item') which was changed to params.key?('request_item') in ticket component.
    # This change started to conflict with other controller action Support::Catalog::ItemsController#purchase_order as this action has request params with key request_item.
    # So we are going with this fix to preserve the scenario.
    defined?(controller_path) && controller_path.eql?('ticket/request_items')
  end

  def support_v2?
    defined?(controller_path) && controller_path.eql?('support/v2/catalog/items')
  end

  def build_attachment_for_api
    return unless attachment_params_present?
    return build_normal_attachments(@service_request, attachment_params_for_api) if !attachment_ids? && params[cname][:attachments]
    associate_ember_attachments(sr_attachment_params, @service_request) if sr_attachment_params.present?
    build_cloud_files_attachments(@service_request, sr_cloud_attachment_params) if sr_cloud_attachment_params.present?
  end

  def attachment_params_present?
    sr_attachment_params.present? || sr_cloud_attachment_params.present?
  end

  def attachment_params_for_api
    params[cname][:attachments].map do |attachment|
      { resource: attachment }
    end
  end

  def process_attachments
    associate_attachments(@service_request, params)
    build_attachments @service_request
  end

  def build_normal_files_attachments(catalog_requested_item, attachments)
    attachment_ids? ? associate_ember_attachments(attachments, catalog_requested_item) :
            build_normal_attachments(catalog_requested_item, attachments.map { |attachment| { resource: attachment } })
  end

  def add_cc_emails
    # TODO: check if provided mail is department only or not
    cc_emails = fetch_valid_emails(params[:cc_emails])
    @service_request[:cc_email] = {cc_emails: cc_emails, fwd_emails: [], reply_cc: cc_emails.dup, tkt_cc: cc_emails.dup}
  end

  def build_attachments(item)
    attachments = params["request_item"].nil? ? [] : params["request_item"][:attachments]
    attachment_builder(item, attachments, params[:cloud_file_attachments])
  end

  # We can remove this and make us of methods in EmberCloudFilesHelper once we deprecate v1 place_order.
  def associate_ember_attachments(attachments, item)
    (attachments || []).each do |key|
      attachment = Account.current.attachments.standalone.find(key) rescue nil
      link_attachment(attachment, item)
    end
  end

  def enqueue_child_creation
    sanitize_enqueue_params
    # to access all requested items in notification placeholder as child may not be created at that point
    $redis_others.mapped_hmset(Itil::RedisKeys::REQUEST_ITEM_SUMMARY % {account_id: current_account.id, ticket_id: @service_request.id}, @values)
    $redis_others.expire(Itil::RedisKeys::REQUEST_ITEM_SUMMARY % {account_id: current_account.id, ticket_id: @service_request.id}, 600)
    args = { account_id: current_account.id,
      parent_id: @service_request.display_id,
      current_user_id: current_user.id,
      requested_item_values: params[:requested_item_values],
      attachments: attachment_from_params.attachments,
      cloud_attachments: attachment_from_params.cloud_attachments }
    args[:workspace_id] = params[:workspace_id] if WorkspaceStrategies::Helpers::ServiceCatalog.fetch('workspace_id_from_param?')
    SidekiqWorker.enqueue(Itil::CreateChildTickets, args)
  end

  def sanitize_enqueue_params
    params[:requested_item_values].each do |_key, item_values|
      next if item_values['item'].blank?
      item_values['item_id'] = item_values.delete('item').try(:id)
    end
  end

  def store_requested_items_values
    @values = ParamsHelper.mark_unsafe(params: params[:requested_item_values]).each_with_object({}) { |(_item_id, values), hsh| hsh[values[:item]&.id || values[:item_id]] = values[:quantity] if values[:selected] }
  end

  def validate_lookup_field_params(item, values)
    attributes = values["requested_item_value_attributes"]
    return unless attributes
    all_lookup_fields = item.all_lookup_fields
    return if all_lookup_fields.blank?
    load_itam_lookup_field_value_from_custom_field_params(item, all_lookup_fields, attributes)
    attributes.each { |k, v| attributes[k] = v.is_a?(Array) ? v.reject(&:blank?).join(',') : v } # Turn array values into string ([1,2] -> '1,2') to support multi-lookup validation
    all_lookup_fields.each do |field|
      next unless attributes[field.name].present?
      unless validate_lookup_field_value(field, attributes[field.name], attributes, lookup_options(field))
        invalid_lookup_id_message = field.field_options['bo_id'].present? ?
          "#{I18n.t('validation.invalid_value')} #{field.label}" : (I18n.t('validation.invalid_value') + " #{field.label}: #{attributes[field.name]}")
        @service_request.errors.add(:invalid_id, invalid_lookup_id_message)
      end
    end
  end

  def lookup_options(field)
    return {} unless LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(field.data_source)
    { only_active: true }
  end

  def new_sr_for_br
    service_request = current_account.service_requests.build(construct_ticket_hash_for_br)
    return service_request unless current_user.agent? || @item.cc_enabled?

    service_request.tap do |sr|
      cc_emails = fetch_valid_emails(params[:cc_emails])
      sr[:cc_email] = {cc_emails: cc_emails, fwd_emails: [], reply_cc: cc_emails.dup, tkt_cc: cc_emails.dup}
    end
  end

  def associate_fd_ticket
    @service_request.integrated_resources.new(
      remote_integratable_id: params[:fd_ticket_id],
      installed_application_id: current_account.freshdesk_account.id
    )
    @service_request.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:freshdesk]
  end

  def reference_fs_ticket
    begin
      fd_config = current_account.freshdesk_account&.configs&.dig(:inputs)
      request_client(Freshdesk::Constants::OBJECT_REFERENCE % {domain: fd_config[:fd_domain], id: fd_config[:integration_id]}, {source_object_id: params[:fd_ticket_id], destination_object_id: @service_request.display_id, destination_object_type: 'fs_service_request', fd_user_id: @auth_params['fd_user_id'], subject: @service_request.subject}, jwt_header(fd_config[:fd_domain])).post
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error While referning freshsevice ticket. Exception- #{e.message}")
    end
  end

  def add_sr_association_errors
    req_item_errors = requested_item_errors
    @service_request.errors.add(:base, req_item_errors) if req_item_errors.present?
  end

  def requested_item_errors
    @service_request.requested_catalog_items.map { |item| item.errors.full_messages }.flatten!
  end

  def attachment_from_params
    @_attachment_params ||= RequestedItem::AttachmentRequestParams.new(params: params, portal_type: :support)
  end

  def sr_attachment_params
    params[cname][:attachments]
  end

  def sr_cloud_attachment_params
    params[cname][:cloud_attachments]
  end

  def attachment_ids?
    true
  end

  def mobile_request?
    try(:is_native_mobile?) || (try(:request) && request.user_agent =~ /Native_Android/)
  end
end
