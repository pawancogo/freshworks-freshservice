class CollabIrisNotificationWorker < BaseWorker
  include Helpdesk::Utils::LocaleMethods

  sidekiq_options queue: :collaboration_publish
  ALLOWED_NOTIFY_KEYS = [:hk_notify, :hk_group_notify].freeze

  def perform(args)
    @noti_info = args.deep_symbolize_keys!
    # Set the current user after locale setting. Since we want to send out emails in acc language commonly
    @current_account = Account.current
    set_locale
    @current_user = User.find(@noti_info[:current_user_id])
    @current_user.make_current
    @ticket = @current_account.tickets.find_by(display_id: @noti_info[:ticket_display_id])
    @sid = @noti_info[:metadata].delete(:sid) # sender_id

    @noti_info[:metadata].each do |noti_key, val|
      next unless ALLOWED_NOTIFY_KEYS.include?(noti_key)
      send("#{noti_key}_push")
    end
  end

  private

    def iris_payload p_type
      action_epoch_time = Time.now.utc
      uuid = UUIDTools::UUID.timestamp_create.hexdigest
      {
        :service=> :freshservice,
        :account_id=>@current_account.id.to_s,
        freshid_account_id: @current_account.freshid_account_id.to_s,
        :payload=>
          {:object=>
            {:type=>:collab,
             :properties=>
              {
               :ticket_id=>@ticket.display_id,
               :actor=> actor_properties,
               subject: @ticket.subject,
               :mid => @noti_info[:mid],
               :updated_at => @noti_info[:updated_at]
              },
           },
           action_epoch: action_epoch_time.to_f,
           action: p_type,
           uuid: uuid
        },
        payload_type: "team_huddle_#{p_type}",
        accept: true,
        event_uuid: uuid,
        event_timestamp: action_epoch_time.to_f,
        action_epoch: action_epoch_time.to_f,
        view: :v2
      }
    end

    def actor_properties
       @actor_hash ||= { :id => @current_user.id, :name => @current_user.name }
    end

    def email_payload email_ids, email_type, group_name=nil
      {
        recipients: email_ids,
        from: @ticket.friendly_reply_email,
        email_config: @ticket.reply_email_config,
        ticket_display_id: @ticket.display_id,
        subject: I18n.t("collaboration.email.#{email_type}_subject", **{
          subject: @ticket.subject, display_id: @ticket.display_id, group_name: group_name
        }),
        email_body: I18n.t("collaboration.email.#{email_type}_html", **{
          curr_name: @current_user.name, convo_msg: @noti_info[:convo_msg],
          ticket_url: @noti_info[:ticket_url], subject: @ticket.subject,
          curr_email: @current_user.email, group_name: group_name
        })
      }
    end

    [:hk_notify, :hk_invite].each do |type|
      define_method "iris_email_#{type}" do |iris_pld, user_ids|
        #construct & return payload for iris notification
        iris_pld[:payload][:object][:properties][:"#{type}_event"] = type
        iris_pld[:payload][:object][:properties][:"#{type}_ids"] = user_ids

        #email_notification
        agents_list = @current_account.agents_details_from_cache.select {|ag| user_ids.include?(ag.id.to_s) }.map(&:email)
        if agents_list.present?
          email_pld = email_payload(agents_list, type)
          TeamHuddleNotifier.send_with_sidekiq(:send_mail, email_pld)
        end
        iris_pld
      end
    end

    def hk_notify_push
      n_users, i_users = [], []

      @noti_info[:metadata][:hk_notify].each {|x| 
        x[:invite] == true ? (i_users << x[:user_id]) : (n_users << x[:user_id])  
      }

      #assigned_agent notification in real time if not sender of message
      if @noti_info[:notify_owner] && @ticket.responder_id
        agent_id = @ticket.responder_id.to_s 
        i_users << agent_id if agent_id != @sid
      end
      
      i_payload = iris_payload(:members)
      i_payload = iris_email_hk_invite(i_payload, i_users) if i_users.present?
      i_payload = iris_email_hk_notify(i_payload, n_users) if n_users.present?

      #iris_notification
      push_to_central(i_payload, :central_v2)
    end

    def hk_group_notify_push
      mentioned_grps = @current_account.groups_from_cache.select { |grp| @noti_info[:metadata][:hk_group_notify].include?(grp.id) }
      mentioned_grps.each do |grp|
        agent_ids = (grp.observer_notification? ? grp.agent_groups.map(&:user_id) : grp.assignable_agent_groups.map(&:user_id)) - [@current_user.id]
        if agent_ids.present?
          #iris_notification
          d_payload = iris_payload(:group)
          d_payload[:payload][:object][:properties][:group_name] = grp.name
          d_payload[:payload][:object][:properties][:agent_ids] = agent_ids
          d_payload[:payload][:object][:properties][:event] = :hk_group_notify
          push_to_central(d_payload, :central_v2)

          #email_notification
          agents_list = @current_account.agents_details_from_cache.select {|ag| agent_ids.include?(ag.id) }.map(&:email)
          d_payload = email_payload(agents_list, :hk_group_notify, grp.name)
          TeamHuddleNotifier.send_with_sidekiq(:send_mail, d_payload)
        end
      end
    end

    def push_to_central payload, handler_type
      sanitized_payload = FreshpipeServices::Sanitizer.sanitize_payload(payload)
      obj = FreshpipeServices::PushToCentral.new(handler_type)
      central_hash = CentralBlueprint.render_as_hash({}, sanitized_payload)
      central_hash[:payload][:object] = sanitized_payload.dig(:payload, :object)
      obj.payload = central_hash
      resp = obj.make_request
      obj.log(Thread.current[:message_uuid], @current_account.id, resp.code, handler_type, payload.dig(:payload, :object, :properties, :ticket_id), "#{payload.dig(:payload, :uuid)}-#{payload.dig(:payload_type)}", obj.partition(resp), obj.offset(resp), {msg: @noti_info[:convo_msg]}) if resp
    end
end