class Itil::ParentChild
  
  class PerformActionOnChildTickets < BaseWorker

    sidekiq_options queue: :relatedtickets
    
      def perform(args)
        account = Account.current
        @parent = account.tickets.find_by(display_id: args[:parent_id])
        @is_exclude_child_incidents = args[:get_exclude_child_incidents]
        update_children(args[:action])
      end

      def close_children
        [::Ticket::TicketField::TicketStatus::CLOSED, :status]
      end

      def exclude_child_ticket_check?
        @is_exclude_child_incidents
      end

      def update_children(action)
        value, key = respond_to?("#{action}_children") ? send("#{action}_children") : [true, action]
        @parent.minor_tickets.where(["#{key} != #{value}"]).each do |ticket|
          if exclude_child_ticket_check? && !ticket.service_request?
            ticket.major_tickets_association&.destroy
          else
            ticket.update_attribute("#{key}", value)
          end
        end
        @parent.remove_related_tickets if action == "deleted" && !@parent.service_request?
      end

  end

  class StageNotification < BaseWorker
    include Helpdesk::Utils::LocaleMethods

    sidekiq_options queue: :relatedtickets

      def perform(args)
        @account = Account.current
        @service_request = @account.tickets.request_type_tickets.find args[:service_request_id]
        @requested_item = @service_request.requested_catalog_items.find args[:requested_item_id] #should check what index it is taking when firing query
        if @requested_item.delivered? || @requested_item.reserved?
          requester_stage_notification
        elsif @requested_item.cancelled?
          if @service_request.major_ticket?
            @requested_item.is_parent? ? cancel_all_children_item_and_notify : requester_stage_notification
          elsif @service_request.minor_ticket?
            agent_stage_cancel_notification(@service_request.major_ticket.responder, @service_request) if @service_request.major_ticket.responder_id
            requester_stage_notification
          else
            requester_stage_notification
          end
        end
      end

      private

      def requester_stage_notification(items_list = nil)
        begin
          ticket = @service_request.minor_ticket? ? @service_request.major_ticket : @service_request
          notify_requested_item_stage_change_to_requester(ticket, items_list)
          notify_requested_item_stage_change_to_sharers(ticket, items_list)
        rescue => e
          NewRelic::Agent.notice_error(e,{ :account_id => @account.id, :notification => "requester_stage_notification"})
        ensure
          User.reset_current_user
          I18n.locale = I18n.default_locale
        end
      end

      def notify_requested_item_stage_change_to_sharers(ticket, items_list = nil)
        return if ticket.cc_emails.blank?
        shared_users = Account.current.users.where(email: ticket.cc_emails)
        return if shared_users.blank?
        condition = { notification_type: Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE_CC, workspace_id: @service_request.workspace_id }
        e_notification = find_stage_notification_with_fallback(condition)

        return unless e_notification.present? && e_notification.requester_notification?

        shared_users.group_by(&:language).each do |_language, sharers|
          EmailHelper.batch_emails(sharers.map(&:email)) do |batch_recepients|
            notify_requested_item_stage_change(ticket, sharers.first, e_notification, batch_recepients, items_list)
          end
        end
      end

      def notify_requested_item_stage_change_to_requester(ticket, items_list = nil)
        condition = { notification_type: Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE, workspace_id: @service_request.workspace_id }
        e_notification = find_stage_notification_with_fallback(condition)

        e_notification ||= @account.email_notifications.create(
          WorkspaceStrategies::Helpers::EmailNotificationTemplates.fetch(:stage_notification_template_params, @account, condition[:workspace_id])
        )
        return unless e_notification.requester_notification?

        notify_requested_item_stage_change(ticket, ticket.requester, e_notification, [ticket.requester.email], items_list)
      end

      def notify_requested_item_stage_change(ticket, user, e_notification, to_emails, items_list = nil)
        begin
          escape_liquid_attributes_prev_val = ticket.escape_liquid_attributes
          ticket.escape_liquid_attributes = true if Account.current.itsm_ticket_subject_html_sanitize?
          set_current_user(user)
          set_locale
          subject, content = e_notification.get_requester_template(user)
          r_template = Liquid::TemplateWrapper.parse(content)
          r_s_template = Liquid::TemplateWrapper.parse(subject)
          template_metadata =
            if Account.current.multiple_portals_itsm_enabled?
              WorkspaceStrategies::Helpers::PlaceholderMethods.fetch(
                'resolve_template_metadata',
                ticket.requester,
                resolution_type: :requester,
                requester: ticket.requester,
                workspace: ticket.workspace,
                source_portal: ticket.try(:source_portal),
                entity: ticket
              )
            else
              {}
            end
          options = {'stage' => @requested_item.stage_name, 'ticket' => ticket, 'service_desk_name_source' => { entity: ticket }}
          params = {
            recipients: to_emails,
            subject: CGI.unescapeHTML(r_s_template.render(options, **template_metadata)),
            ticket: ticket,
            notification_type: e_notification.notification_type,
            email_body_html: r_template.render(options.merge({'cancel_reason' => @requested_item.cancel_reason,
              'items_list' => items_list ? items_list.join("<br/>") : @requested_item.item.name}), **template_metadata)
          }
          Itil::Notifier.default_notification(params).deliver_custom
        ensure
          ticket.escape_liquid_attributes = escape_liquid_attributes_prev_val
        end
      end

      def cancel_all_children_item_and_notify #should we index stage??
        cancelled_code = Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled]
        grouped_requested_items = @account.requested_catalog_items.includes([:item, :service_request => :responder]).where.not(
          stage: cancelled_code).where(service_request_id: @service_request.related_ticket_ids).group_by(&:service_request)

        overall_item_names = []

        grouped_requested_items.each do |ticket, requested_items|
          item_names = requested_items.map {|ri| ri.item.name}
          ticket.requested_catalog_items.update_all_in_batches({ stage: cancelled_code, remarks: @requested_item.remarks }, "stage != #{cancelled_code}", { exec_method_name: { push_to_central_v2: nil }})
          agent_stage_cancel_notification(ticket.responder, ticket, item_names) if (@service_request.id != ticket.id) && ticket.responder_id
          overall_item_names.concat(item_names)
        end
        requester_stage_notification(overall_item_names)
      end

      def agent_stage_cancel_notification(addressed_to, ticket, items_list = nil)
        begin
          return if addressed_to.nil?

          params = {
            :recipients => addressed_to.email,
            :addressed_to => addressed_to.name,
            :subject => "Item #{@requested_item.stage_name} - #{ticket.subject}",
            :stage => @requested_item.stage_name,
            :cancel_reason => @requested_item.cancel_reason,
            :items_list => items_list ? items_list.join("<br/>") : @requested_item.item.name,
            :ticket => ticket,
            service_desk_name: @account.portal_name
          }
          Itil::Notifier.agent_stage_notification(params).deliver_custom
        rescue => e
          NewRelic::Agent.notice_error(e,{ :account_id => @account.id, :notification => "agent_stage_notification" })
        end
      end

    private

    def find_stage_notification_with_fallback(condition)
      e_notification = @account.email_notifications.find_by(condition)

      # Only fallback if no workspace-specific notification exists and we're not already looking at global workspace
      if e_notification.nil? && WorkspaceStrategies::Helpers::EmailNotificationTemplates.fetch(:stage_notification_fallback_strategy) == :use_global_fallback
        global_condition = condition.merge(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        e_notification = @account.email_notifications.find_by(global_condition)
      end

      e_notification
    end

    def set_current_user(user)
      user.make_current
    end
  end

end