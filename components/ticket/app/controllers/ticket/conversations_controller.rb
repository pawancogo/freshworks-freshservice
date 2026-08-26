class Ticket::ConversationsController < Ticket::ApplicationController
  include Ticket::TicketConcern
  include EmberCloudFilesHelper
  include Redis::TicketsRedis
  include Redis::RedisKeys
  include ClosureRulesErrorsHelper
  include BusinessRules::ExecControllerMethods
  include ArchivalConcern
  include StrongParams::Ticket
  include Helpdesk::Utils::LocaleMethods
  include Freddy::FreddyCopilotMetricsConcern

  COPILOT = ::Freddy::CopilotConstants

  around_replica_for(actions: %i[ticket_conversations fetch_conversations])

  before_action :check_edit_privilege, only: [:update]
  before_action :access_denied_if_public_api, only: [:create_collab_note]
  before_action :can_send_user?, only: [:create, :reply, :create_collab_note]
  before_action :load_parent_ticket, except: [:update, :destroy, :restore, :note_forward_template, :private_note_reply, :private_note_forward]
  before_action :permit_params, only: [:create, :update, :reply, :forward, :reply_document]
  before_action :permit_collab_params, only: [:create_collab_note]
  before_action :validate_params, only: [:create, :update, :reply, :forward, :save_reply_draft, :reply_document, :create_collab_note]
  before_action :collab_entry_exists?, only: [:create_collab_note]
  before_action :build_collab_note_body, only: [:create_collab_note]
  before_action :set_from_email, only: [:reply]
  before_action :sanitize_params, only: [:create, :update, :reply, :forward, :reply_document, :create_collab_note]
  before_action :check_privilege, except: [:update]
  before_action :build_object, only: [:create, :reply, :forward, :reply_document, :create_collab_note]
  before_action :delegator_validation, only: [:create, :update, :reply, :forward, :reply_document]
  before_action :validate_checklist_for_document, only: [:reply_document]
  before_action :sanitize_ticket_params, :send_and_set_validations, only: [:create, :reply]
  before_action :set_item_attributes, only: [:reply, :forward, :reply_document]
  before_action :check_create_privilege, only: [:create]
  before_action :set_locale, only: [:reply_template]

  def create
    render_custom_errors(@item) and return unless create_note
    update_ticket_properties || (render_custom_errors(@ticket) and return) if @send_and_set
    if @render_options && @render_options.key?(:render_blueprint)
      render_blueprint(@render_options, @item)
    else
      render_view(blueprint, @item, 201, {view: (private_api? ? :private_api_show : :api_show), ticket_id: @ticket.display_id, send_and_set: @send_and_set, root: :conversation, include: %w(ticket_status stats)}, true)
    end
  end

  def create_collab_note
    render_custom_errors(@item) and return unless create_note
    SidekiqWorker.enqueue(ServiceBot::Msteams::CollaborationThreadMessageWorker, params.dig(cname, :conversation_thread_info).merge({ current_user_id: current_user.id })) if params[cname][:post_to_collab_thread].present?
    render_view(blueprint, @item, 201, {view: :private_api_show, ticket_id: @ticket.display_id, root: :conversation, include: %w(ticket_status stats)}, true)
  end

  def collab_entry_exists?
    collab_entry = @ticket.collabs.detect { |collab_entry| collab_entry.group_id == params.dig(cname, :conversation_thread_info, :group_id).to_i }
    render_errors({ message: I18n.t('answer_bot.templates.collaboration_restriction_message', mod: 'ticket') }, { code: :item_not_found }) and return if collab_entry.blank?
  end

  def build_collab_note_body
    params.dig(cname, :conversation_thread_info, :note_action_type).eql?(Ticket::ConversationConstants::NOTE_ACTION_TYPE[0]) ? build_conversation_body : build_conv_summary_body
  end

  def build_conversation_body
    text_size = params[cname][:body].present? ? params[cname][:body].size : 0
    conversations_html = ServiceBot::Collaboration::ConversationNoteHtml.new(params.dig(cname, :conversation_thread_info).merge({ text_size: text_size })).call
    render_errors({ message: :import_conversation_error }, { code: :no_content }) and return if conversations_html.blank?
    params[cname][:body] = "#{ServiceBot::Collaboration::Constants::EDITABLE_NOTE_CONTENT_DIV_CLASS}#{params[cname][:body].presence || ''}#{ServiceBot::Collaboration::Constants::DIV_END_TAG}#{conversations_html}"
  end

  def build_conv_summary_body
    params[cname][:body] = ServiceBot::Collaboration::ConversationSummaryNoteView.new(params.dig(cname, :conversation_thread_info).merge( body: params.dig(cname, :body))).call
  end

  def access_denied_if_public_api
    access_denied unless private_api?
  end

  def update
    @item.notable = @ticket # assign notable instead of id as the object is already loaded.
    build_attachments
    @item.assign_element_html(params[cname][:note_body_attributes], 'body') if params[cname][:note_body_attributes]
    render_custom_errors(@item) and return unless @item.update_note_attributes(params[cname])
    render_view(blueprint, @item, 200, {view: (private_api? ? :private_api_show : :api_show), ticket_id: @ticket.display_id, root: :conversation})
  end

  def reply
    render_custom_errors(@item) and return unless create_note
    update_ticket_properties || (render_custom_errors(@ticket) and return) if @send_and_set

    event_type = freddy_generated_response? ? Freddy::CopilotConstants::TRS_ACTIONS[:SUGGESTED_RESPONSE_ACCEPTED] : Freddy::CopilotConstants::TRS_ACTIONS[:MANUAL_REPLY]
    log_copilot_metrics(event_type: event_type, context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:RESPONSE_SUGGESTER], ticket_ids: @ticket.display_id, extra_params: copilot_extra_params)
    send_copilot_analytics(context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:RESPONSE_SUGGESTER], action: event_type) if freddy_generated_response?

    add_notes_to_related if @conversation_validation.add_to_related
    # clear_reply_draft - can be hit as a separate api on reply success call
    remove_tickets_redis_key(draft_key)
    create_solution_article if @conversation_delegator.kbase_email_included && privilege?(:publish_solution)
    view = :api_reply
    view = @send_and_set ? :private_api_send_and_set_reply : :private_api_reply if private_api?
    render_view(blueprint, @item, 201, {view: view, ticket_id: @ticket.display_id, root: :conversation, include: %w(ticket_status stats)})
  end

  def forward
    render_custom_errors(@item) and return unless create_note
    create_solution_article if @conversation_delegator.kbase_email_included && privilege?(:publish_solution)
    render_view(blueprint, @item, 201, {view: :private_api_forward, ticket_id: @ticket.display_id, root: :conversation})
  end

  def destroy
    @item.update_attribute(:deleted, true)
    head 204
  end

  def restore
    @item.update(deleted: false)
    render_view(blueprint, @item, 200, {view: :private_api_index, select_fields: [:phone, :user, :feedback], ticket_id: @ticket.display_id, root: :conversation})
  end

  def ticket_conversations
    return if validate_filter_params
    conversations = load_conversations
    paginated_items = paginate_item_cursors(conversations, per_page + 1)
    notes_count = ticket_notes_count
    add_total_entries(notes_count)
    meta = { count: notes_count, has_more: paginated_items.size > per_page }

    @items = paginated_items[0...per_page]
    if @render_options && @render_options.key?(:render_blueprint)
      render_blueprint(@render_options, @items)
    else
      view = private_api? ? :private_api_index : :api_index
      render_view(blueprint, @items, 200, {view: view, select_fields: @conv_filter_validator.include_array.map(&:to_sym), meta: meta, ticket_id: @ticket.display_id, root: :conversations, is_private_api: private_api?})
    end
  end

  def paginate_item_cursors(items, per_page)
    # in order to avoid unnecessary count query pagy_countless is used.
    items = params[:page_token].present? ? items.by_reference_id(params[:page_token].to_i, params[:order_type]) : items
    pagy, paginated_items = items.is_a?(Array) ? pagy_array(items, items: per_page, page: page) :
      pagy_countless(items, items: per_page, page: page, outset: offset)
    add_link_header(page: (page + 1)) if pagy.next
    paginated_items
  end

  def fetch_conversations
    return if validate_filter_params
    render_view(blueprint, paginate_items(load_conversations), 200, {view: :public_api_view, select_fields: @conv_filter_validator.include_array.map(&:to_sym), root: :conversations})
  end

  def get_reply_draft
    @response_data = get_tickets_redis_key(draft_key)
    render "/response", status: :ok
  end

  def save_reply_draft
    count, tries = 0, 3
    begin
      draft_data = Helpdesk::HtmlSanitizer.clean(@conversation_validation.body)
      set_tickets_redis_key(draft_key, draft_data)
    rescue Exception => e
      NewRelic::Agent.notice_error(e, {key: draft_key,
        value: draft_data,
        description: "Redis issue",
        count: count})
      count += 1 and retry if count < tries
    end
    head 204
  end

  def clear_reply_draft
    remove_tickets_redis_key(draft_key)
    event_type = COPILOT::TRS_ACTIONS[:CANCELLED_RESPONSE]
    context_type = COPILOT::CONTEXT_TYPES[:RESPONSE_SUGGESTER]
    log_copilot_metrics(event_type: event_type, context_type: context_type, ticket_ids: @ticket.display_id)
    send_copilot_analytics(context_type: context_type, action: event_type)
    head 204
  end

  def reply_forward_template
    options = { view: action, root: action, quoted_text: quoted_text(@ticket, action.eql?(:forward_template)), meta: { signature: agent_signature, follow_up: follow_up?, first_response: first_response? } }
    if action.eql?(:reply_template)
      template_metadata =
        if Account.current&.multiple_portals_itsm_enabled?
          WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
            'resolve_template_metadata',
            @ticket.requester,
            resolution_type: :requester,
            requester: @ticket.requester,
            workspace: @ticket.workspace,
            source_portal: @ticket.try(:source_portal)
          )
        else
          {}
        end
      resolved_portal = template_metadata.dig(:registers, :resolved_portal) || Account.current.main_portal_from_cache
      options.merge!(
        template: parsed_reply_template(@ticket, nil, ember_source?, template_metadata),
        resolved_portal: resolved_portal
      )
    end
    log_copilot_metrics(event_type: "eligible_ticket", context_type: "response_suggester", ticket_ids: @ticket.display_id, extra_params: copilot_extra_params)
    render_view(blueprint, @ticket, 200, options)
  end

  alias reply_template reply_forward_template
  alias forward_template reply_forward_template

  def reply_ai_options
    render_view(blueprint, @ticket, 200, { view: :reply_ai_options })
  end

  def note_forward_template
    options = {view: :note_forward_template, root: :note_forward_template, quoted_text: quoted_text(@item, action.eql?(:forward_template)), meta: { signature: agent_signature  }}
    render_view(blueprint, @item, 200, options)
  end

  def private_note_template
    options = { view: action, root: action, quoted_text: quoted_text(@item, action.eql?(:private_note_forward)), meta: { signature: agent_signature } }
    render_view(blueprint, @item, 200, options)
  end

  alias private_note_reply private_note_template
  alias private_note_forward private_note_template

  def reply_document
    render_custom_errors(@item) and return unless create_note
    @catalog_requested_document.update(note_id: @item.id, status: :completed)  # TODO: note_id update can be removed if esm_doc_list_view_m1 is enabled
    render_view(blueprint, @item, 200, {view: :private_api_show, ticket_id: @ticket.display_id, root: :conversation})
  end

  def self.wrap_params
    Ticket::ConversationConstants::WRAP_PARAMS
  end

  private

      def nscname
        "conversation"
      end
  
      def blueprint
      ::Ticket::NoteBlueprint
    end

    def copilot_extra_params
      {
        "freddy_message_id" => params[:freddy_message_id],
        "submitted_response" => params[:body]
      }
    end

    AI_GENERATED_PARAMS = %i[response_suggested acknowledgement_generated more_info_generated follow_up_generated confirm_resolution_generated].freeze

    def freddy_generated_response?
      AI_GENERATED_PARAMS.any? { |param| params[param].present? }
    end

    def send_copilot_analytics(context_type:, action:)
      return unless current_user.copilot_abilities_role?
      Freddy::CopilotReportsGenerate.new(params: {
        action: action,
        context_type: context_type,
        ticket_id: @ticket.display_id,
        user_id: current_user.id
      }).call
    end

    def draft_key
      HELPDESK_REPLY_DRAFTS % { account_id: current_account.id, user_id: current_user.id, ticket_id: @ticket.id}
    end

    def agent_signature
      agent_signature = current_user.agent.signature_value
      # This is added to avoid adding empty new lines in froala editors.
      # This will be a temp workaround until we sort out a solution in froala editor or reset siganture_html to NULL during signature reset in profile settings.
      # CMD + A then delete - adds <p><br></p> without new line
      # delete - adds <p><br></p>\n with new line
      %W(<p><br></p>\n <p><br></p>).include?(agent_signature) ? nil : agent_signature
    end

    # def decorator_options
    #   super({ ticket: @ticket })
    # end

    def after_load_object
      load_notable_from_item # find ticket in case of APIs which has @item.id in url

      # should not support update/destroy action for archived ticket notes
      render_request_error(:cant_perform_action_on_archived_ticket, 403) if @ticket&.archive_ticket? && !load_archive_supported_actions.include?(action)

      return false if @ticket && !verify_ticket_permission(api_current_user, @ticket) # Verify ticket permission if ticket exists.
      return false if update? && !can_update?
      check_agent_note if update? || destroy?
    end

    def set_item_attributes
      @item.email_config_id = @conversation_delegator.email_config_id
      return unless current_action?('reply')
      @item.send_survey = @conversation_validation.send_survey ? 1 : 0
      @item.include_surveymonkey_link = @conversation_validation.send_sm_link ? 1 : 0
      return unless translate_reply?

      @item.translation_in_progress = true
      @item.translated_lang = @ticket.ticket_lang_change.presence || @ticket.ticket_lang
      @item.translated_reply_content = params[cname].delete(:translated_body)
    end

    def create_solution_article
      body_html = @item.full_text_html
      # title is set only for API if the ticket subject length is lesser than 3. from UI, it fails silently.
      title = @ticket.subject.length < 3 ? "Ticket:#{@ticket.display_id} subject is too short to be an article title" : @ticket.subject
      Helpdesk::KbaseArticles.create_article_from_note(current_account, @item.user, title, body_html, @attachments)
    end

    def create_note
      if @item.user_id
        @item.user = @user if @user
      else
        @item.user = api_current_user
      end # assign user instead of id as the object is already loaded.
      @item.notable = @ticket # assign notable instead of id as the object is already loaded.
      @item.notable.account = current_account
      build_attachments
      @item.attachments = @item.attachments # assign attachments so that it will not be queried again in model callbacks
      @item.inline_attachments = @item.inline_attachments
      @item.ms_note = true if @channel_param == "msteams"
      @item.skip_automation = true if @send_and_set && privilege?(:edit_ticket_properties, options: { workspace_id: @ticket.workspace_id })
      set_private_note_attr
      @item.link_document(@catalog_requested_document) if Account.current.esm_doc_list_view_m1? && reply_document_action?(action_name) && @catalog_requested_document.present?
      note = @item.save_note
      send_summary_log if note
      note
    end

    def set_private_note_attr
      return unless params[:private_note_reply] || params[:private_note_forward]
      @item.private_note_reply = true if params[:private_note_reply].present?
      @item.private_note_forward = true if params[:private_note_forward].present?
    end

    def build_attachments
      build_normal_attachments(@item, @attachments) and return unless private_api?
      if @attachments
        associate_parent_attachments if current_action?('forward')
        if reply_document_action?(action_name)
          @attachments.each do |key|
            attachment = Account.current.attachments.find(key)
            @item.validate_attachment_size({content: attachment.content})
            @item.attachments << attachment unless Account.current.esm_doc_list_view_m1?
          end
        else
          associate_attachments(@attachments, @conversation_validation.add_to_related)
        end
      end
      build_cloud_files_attachments(@item, @cloud_attachments) if @cloud_attachments
      associate_shared_attachments(@shared_attachments) if @shared_attachments
    end

    def associate_parent_attachments
      valid_ids = @ticket.all_attachments.map(&:id) | get_associated_note_attachments
      parent_ids = valid_ids & @attachments
      return unless parent_ids.present?
      parent_attachments = current_account.attachments.where(id: parent_ids)
      attachment_arr = parent_attachments.each_with_object([]) { |attach, arr| arr << {resource: attach.resource} }
      build_normal_attachments @item, attachment_arr, true
      @attachments -= parent_ids
    end

    def get_associated_note_attachments
      note_id = params[cname].delete(:conversation_id)
      return [] unless note_id
      note = @ticket.notes.find(note_id)
      return [] unless note
      result = note.attachments.ids
      result.concat(note.shared_attachments.pluck(:attachment_id))
    end

    def update_ticket_properties# send_and_set_as
      return unless privilege?(:edit_ticket_properties, options: { workspace_id: @ticket.workspace_id })

      @ticket.note_observer_changes = @item.note_observer_changes
      @ticket.send_and_set = true
      @ticket.update_ticket_attributes(@ticket_attrs)
    end

    def sanitize_ticket_params
      return unless (@send_and_set = (ember_source? || is_native_mobile?) && @ticket_attrs.present?)
      @ticket_attrs.delete(:br_validation_excludes) if @ticket_attrs.key?(:br_validation_excludes)
      @ticket_attrs.delete(:attachments) if @ticket_attrs.key?(:attachments)
      if @ticket_attrs[:custom_fields].present?
        @ticket_fields = Account.current.active_ticket_fields_from_cache.select { |x| !x.field_type.eql?('custom_content') }
        @name_mapping = ::Ticket::TicketsValidationHelper.name_mapping(@ticket_fields) # -> {:text_1 => :text}
        ParamsHelper.modify_custom_fields(@ticket_attrs[:custom_fields], @name_mapping.invert)

        checkbox_names = ::Ticket::TicketsValidationHelper.custom_checkbox_names(@ticket_fields)
        ParamsHelper.assign_checkbox_value(@ticket_attrs[:custom_fields], checkbox_names) if checkbox_names
      end
      ParamsHelper.assign_and_clean_params({ custom_fields: :custom_field, type: :ticket_type, tags: :tag_names }, @ticket_attrs)
      ParamsHelper.convert_values_to_ids(@ticket, @ticket_attrs[:custom_field])
    end

    def add_notes_to_related
      SidekiqWorker.enqueue(AddNoteToRelatedTickets, {account_id: @item.account_id, note_id: @item.id })
    end

    def set_custom_errors(item = @item)
      ErrorHelper.rename_error_fields({ notable_id: :ticket_id, user: :user_id }, item)
    end

    def can_update?
      # note without source type as 'note'/'document' should not be allowed to update
      unless @item.source == Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'] || (@item.source == Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['contextual_collab_note'] && private_api?)
        render_405_error(['DELETE'])
        return false
      end
      true
    end

    def load_archive_supported_actions
      [:ticket_conversations]
    end

    def load_parent_ticket # Needed here in controller to find the item by display_id
      @ticket ||= current_account.tickets.find_by(display_id: params[:id]) || fetch_archived_entity(params[:id], true)
      log_and_render_404 and return unless @ticket
      return if verify_ticket_permission(api_current_user, @ticket, false) || (sharer_allowed_actions? && shared_ticket_access?)

      render_request_error :access_denied, 403 # return 403 if no ticket or sharer access
    end

    def check_create_privilege
      return if params[:private].nil? || ActiveModel::Type::Boolean.new.cast(params[:private])
      return if ( api_current_user.try(:agent?) && api_current_user.privilege?(:reply_ticket, @ticket) ) || @ticket.requester_id == api_current_user.id
      access_denied
    end

    def check_privilege
      return true if sharer_allowed_actions? && shared_ticket_access?
      access_denied and return false unless valid_edit_conversation_privilege? if Ticket::ConversationConstants::EDIT_CONVERSATION_ACTIONS.include?(action)
      super
    end

    def check_edit_privilege
      @item.notable.workspace.make_current if Workspace.multi_workspace_mode? && @item.notable.workspace.present?
      return if api_current_user.try(:agent?) && (api_current_user.privilege?(:edit_note) || (api_current_user.privilege?(:edit_note_own) && api_current_user.owns_object?(@item)))
      access_denied
    end

  def valid_edit_conversation_privilege?
    privilege?(:edit_conversation, @ticket, options: { workspace_id: @ticket.workspace_id })
  end

    def sharer_allowed_actions?
      create? || current_action?('ticket_conversations')
    end

    def shared_ticket_access?
      @ticket ||= current_account.tickets.find_by(display_id: params[:id]) || fetch_archived_entity(params[:id], true)
      log_and_render_404 and return unless @ticket
      @ticket.sharer_access?(api_current_user)
    end

    def load_notable_from_item
      @ticket = @item.notable
    end

    def load_object
      current_action?('restore') ? super : (super scoper.visible.exclude_source('meta'))
    end

    def scoper
      current_account.notes
    end

    def accessible_permit_keys
      const_name = private_api? ? "#{action_name.upcase}_PRIVATE_FIELDS" : "#{action_name.upcase}_FIELDS"
      field = "Ticket::ConversationConstants::#{const_name}".constantize
      field |= ::Ticket::ConversationConstants::ADMIN_SUPPORTED_FIELDS if create_note_or_reply_action? && !private_api? && (current_user.is_admin? || current_user.is_account_admin?)
      params['br_validation_excludes'] = params[cname]['helpdesk_ticket'].delete('br_validation_excludes') if params[cname]['helpdesk_ticket']
      params[cname].delete(:translate_reply) if current_action?('reply')
      permit_keys = ::Ticket::ApiTicketConstants::UPDATE_TICKET_PROPERTIES_FIELDS | [:ticket_type, custom_fields: custom_fields_permit_keys(ember: true)]
      permit_keys |= ::Ticket::ApiTicketConstants::WORKLOAD_MANAGEMENT_FIELDS if current_account.workload_management_enabled?
      params[cname][:helpdesk_ticket] = params[cname][:helpdesk_ticket].permit(*permit_keys) if params.dig(cname, :helpdesk_ticket)
      field
    end

  def set_from_email
    params[cname][:from_email] = @ticket.reply_email_config.reply_email if @ticket && params[cname][:from_email].blank?
  end

  def permit_collab_params
    fields = Ticket::ConversationConstants::CREATE_PRIVATE_FIELDS | Ticket::ConversationConstants::CREATE_COLLAB_NOTE_FIELDS
    params[cname].permit(*(fields))
  end

    def validate_params
      @conversation_validation = Ticket::ConversationValidation.new(params[cname], @item, string_request_params?, action_name)
      render_errors @conversation_validation.errors, @conversation_validation.error_options unless @conversation_validation.valid?
    end

    def sanitize_params
      prepare_array_fields "Ticket::ConversationConstants::#{action_name.upcase}_ARRAY_FIELDS".constantize.map(&:to_sym)
      # set source only for create/reply action not for update action. Hence TYPE_FOR_ACTION is checked.
      if Ticket::ConversationConstants::TYPE_FOR_ACTION.key?(action_name)
        params[cname][:source] =  params[cname][:private_note_reply].present? ? Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'] : Ticket::ConversationConstants::TYPE_FOR_ACTION[action_name]
        # only note can have choices for private field. If it a private note reply/forward action then private field is set to be true.
        params[cname][:private] = false unless params[cname][:source] == Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'] || (params[cname][:source] == Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['forward_email']) || params[cname][:private_note_forward] || params[cname][:source] == Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['reply_document'] || params[cname][:source] == Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['contextual_collab_note']
      end
      # Set ticket id from already assigned ticket only for create/reply action not for update action.
      params[cname][:notable_id] = @ticket.id if @ticket

      ParamsHelper.assign_and_clean_params({ notify_emails: :to_emails }, params[cname])
      if private_api?
        @shared_attachments, @cloud_attachments = params[cname][:shared_attachments], params[cname][:cloud_attachments]
        ParamsHelper.clean_params([:shared_attachments, :cloud_attachments], params[cname])
        @ticket_attrs = params[cname].delete(:helpdesk_ticket)# send_and_set
        @ticket_attrs['br_validation_excludes'] = params['br_validation_excludes'] if @ticket_attrs.present?
      end
      build_note_body_attributes
      if reply_document_action?(action_name)
        @catalog_requested_item = Catalog::RequestedItem.find(params[cname]['requested_document_attributes']['requested_item_id'])
        params[cname].delete(:requested_document_attributes)
        @catalog_requested_document = @catalog_requested_item.requested_documents.active.unpublished.last
        if Account.current.esm_doc_list_view_m1?
          attachment = @catalog_requested_document&.direct_attachment
          @attachments = [attachment.id] if attachment.present?
          params[cname].delete(:attachments)
        else
          attachment = Helpdesk::Attachment.where(attachable_id: @catalog_requested_document.id, attachable_type: 'Catalog::RequestedDocument').order(updated_at: :desc).first
          @attachments = [attachment.id]
          params[cname][:attachments] = [attachment]
        end
      elsif params[cname][:attachments]
        params[cname][:attachments] = params[cname][:attachments].map { |att| { resource: att } } if !private_api?
        @attachments = params[cname].delete(:attachments)
      end
      @channel_param = params[:conversation].delete(:channel)
    end

    def delegator_validation
      @conversation_delegator = ConversationDelegator.new(@item, params[cname], @ticket, params['action'])
      render_custom_errors(@conversation_delegator, true) unless @conversation_delegator.valid?
    end

    def send_and_set_validations
      return unless @send_and_set
      validate_business_rules(:agent, :edit_form, @ticket_attrs, nil, @ticket, false, nil, { render: true, api_layer: true })
      return if performed?
      validate_closure_rules_for_ember(@ticket, @ticket_attrs)
    end

    def render_business_rule_error
      @response_data = populate_private_api_br_errors(@ticket.errors[:business_rules])
      render '/response', status: @response_data.delete(:status)
    end

    def check_agent_note
      render_request_error(:access_denied, 403) if @item.user && @item.user.customer?
    end

    def validate_filter_params
      params.permit(*Ticket::ConversationConstants::CONVERSATION_INDEX_FIELDS, *ApiConstants::DEFAULT_INDEX_FIELDS)
      @conv_filter_validator = Ticket::ConversationFilterValidation.new(params, nil, true)
      render_custom_errors(@conv_filter_validator, true) unless @conv_filter_validator.valid?
    end

    def build_note_body_attributes
      if params[cname][:body]
        note_body_hash = { note_body_attributes: { body_html: params[cname][:body] } }
        note_body_hash[:note_body_attributes][:id] = @item.note_body.id if current_action?('update')
        note_body_hash[:note_body_attributes][:full_text_html] = params[cname][:full_text] if current_action?('reply') && params[cname][:full_text]
        params[cname].merge!(permit_hash(note_body_hash)).tap do |t|
          t.delete(:body) if t[:body]
          t.delete(:full_text) if t[:full_text]
        end
      end
    end

    def valid_content_type?
      return true if super
      allowed_content_types = Ticket::ConversationConstants::ALLOWED_CONTENT_TYPE_FOR_ACTION[action_name.to_sym] || [:json]
      allowed_content_types.include?(request.content_mime_type.ref)
    end

    def render_blueprint(options, obj)
      blueprint_render = options[:render_blueprint]
      render_view(blueprint_render[:blueprint_class], obj, blueprint_render[:status], blueprint_render[:blueprint_options])
    end

    def load_conversations
      ticket_notes = @ticket.notes.visible(@ticket)
      # To fetch private and forward conversation for user when user has no privilege to the ticket and the ticket is shared.
      ticket_notes = ticket_notes.where(private: false)
                                 .or(ticket_notes.where("(private = ? OR source = ?) AND JSON_CONTAINS(meta_info->'$.to_cc_bcc_ids', CAST(? AS JSON))",
                                                        true, Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['forward_email'], api_current_user.id))
                                 .or(ticket_notes.where(user_id: current_user.id)) if shared_ticket_access? && !verify_ticket_permission(api_current_user, @ticket, false)
      @ticket_notes = ticket_notes.exclude_source('meta')
      @ticket_notes.preload(conditional_preload_options).order(order_clause(params))
    end

    def ticket_notes_count
      @ticket_notes.count
    end

    def order_clause(params)
      order_by = params[:order_by] || Ticket::ConversationConstants::DEFAULT_ORDER_BY
      order_type = params[:order_type] || Ticket::ConversationConstants::DEFAULT_ORDER_TYPE
      sub_order_by = Ticket::ConversationConstants::DEFAULT_SUB_ORDER_BY
      { order_by => order_type, sub_order_by => order_type }
    end

    def conditional_preload_options
      preload_options = [:schema_less_note, :note_body, :attachments, :phone_call]
      return preload_options unless private_api?
      preload_options << :cloud_files
      preload_options << { requested_document: [:draft_attachments, :attachment, { requested_item: :item }] } if Account.current.esm_doc_list_view_m1?
      @conv_filter_validator.include_array.each do |assoc|
        preload_options << (Ticket::ConversationConstants::INCLUDE_PRELOAD_MAPPING[assoc] || assoc)
      end
      preload_options
    end

    def create_note_or_reply_action?
      action_name.eql?('create') || action_name.eql?('reply')
    end

    def translate_reply?
      params[:translate_reply] && translation_supported_language?
    end

    def translation_supported_language?
      effective_lang = @ticket.ticket_lang_change.presence || @ticket.ticket_lang
      (effective_lang != Language::UNSUPPORTED) && ![Language::UNSUPPORTED, effective_lang].include?(params[:detected_lang])
    end

    def reply_document_action?(action_name)
      Ticket::ConversationConstants::TYPE_FOR_ACTION.invert[Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document']] == action_name
    end

    def validate_checklist_for_document
      return if @catalog_requested_item.checklist_completed?

      render_errors({ stage: :checklist_mandatory_items_incomplete })
    end

  def follow_up?
    return false if @ticket.agent_responded_at.blank?
    return true if @ticket.requester_responded_at.blank?
    @ticket.requester_responded_at < @ticket.agent_responded_at
  end

    def first_response?
      @ticket.notes.visible.include_source('email').blank?
    end

  def validatable_workspace_id
    @item&.notable&.workspace_id || @ticket.workspace_id
  end
  def send_summary_log
    return unless @item.conversation_from_summary?
    context_type = Freddy::CopilotConstants::CONTEXT_TYPES[:TICKET_SUMMARY]
    if params[:action] == 'create'
      event_type = Freddy::CopilotConstants::SUMMARY_ACTIONS[:TICKET_SUMMARY_ADDED_AS_NOTE]
      log_copilot_metrics(event_type: event_type, context_type: context_type, ticket_ids: @ticket.display_id, extra_params: {freddy_message_id: @ticket.freddy_message_id, initiated_by: @item.user.try(:id), summary: params[cname][:body]})
      send_copilot_analytics(context_type: context_type, action: event_type)
    else
      event_type = Freddy::CopilotConstants::SUMMARY_ACTIONS[:TICKET_SUMMARY_IS_FORWARDED]
      log_copilot_metrics(event_type: event_type, context_type: context_type, ticket_ids: @ticket.display_id, extra_params: {freddy_message_id: @ticket.freddy_message_id, initiated_by: @item.user.try(:id), summary: params[cname][:body]})
      send_copilot_analytics(context_type: context_type, action: event_type)
    end
  end

    # Since wrap params arguments are dynamic & needed for checking if the resource allows multipart, placing this at last.
    wrap_parameters(*wrap_params)
end
