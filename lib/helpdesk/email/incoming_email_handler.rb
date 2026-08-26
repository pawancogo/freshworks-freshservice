# frozen_string_literal: true

module Helpdesk
  module Email
    # handles the requsts of incoming emails from email service and creates ticket/note.
    class IncomingEmailHandler
      include Redis::OthersRedis
      include Redis::RedisKeys
      include EnvelopeParser
      include Helpdesk::ProcessByMessageId
      include ParserUtil
      include EmailCommands
      include Helpdesk::DetectDuplicateEmail
      include ActionView::Helpers::TagHelper
      include ActionView::Helpers::TextHelper
      include ActionView::Helpers::UrlHelper
      include WhiteListHelper
      include Helpdesk::Utils::ManageCcEmails
      include Helpdesk::Permission::Ticket
      include Helpdesk::Email::EmailProcessingMethods
      include Helpdesk::Permission::User
      include Helpdesk::Email::Msp::HandlerMethods

      MAXIMUM_CONTENT_LIMIT = 300.kilobytes

      LOGS = {
          inactive_workspace: 'Inactive Workspace',
          not_allowed_domain: 'Active Workspace; Valid to_email; But from_email domain not in workspace accepted domains set',
          invalid_domain: 'Global Workspace; All workspace have persimissble_domain; And from_email domain does not match any existing workspace persimissble_domain',
          domain_without_workspace: 'Domain does not have workspace',
          workspace_without_email_config: 'Workspace does not email_config',
          user_does_not_belong_to_client: 'User does not belong to client'
        }.deep_freeze

      KBASE = 'kbase'.freeze

      class UserCreationError < StandardError
      end

      class ShardMappingError < StandardError
      end

      class IncomingEmailConflictError < StandardError
      end

      attr_accessor :params, :additional_emails, :account, :to_email, :from_email, :email_config, :reset_context

      def initialize(params)
        @params = params
      end

      def perform
        return if collab_email_reply? # block all email related to collab based on subject
        fetch_account_and_parse_params do
          result = {}
          Rails.logger.info("Email Received :: account_id: #{account.id}, message_id: #{message_id}, attachments: #{params[:attachments]}")
          kbase_email = account.kbase_email
          if (to_email[:email] != kbase_email) || (get_envelope_to.size > 1)
            email_processing_log "No valid email config found!" and return if email_config.nil?
            email_processing_log "Email config belongs to archived workspace!" and return if email_config.workspace.archived?
            email_processing_log(LOGS[:inactive_workspace]) and return if current_context.inactive?
            Rails.logger.info("WS Email Collab: Email config found for workspace: #{email_config.workspace.display_id}, email_config: #{email_config.id}")
            if from_email[:email].to_s.downcase == email_config.reply_email.to_s.downcase
              email_processing_log "From-email and reply-email are same!", to_email[:email]
              send_contact_code_notification(:looping_email_issue, {acc_id: account.id, ws_id: current_context.try(:display_id), portal_email: email_config.reply_email, sender_email: from_email[:email] } ) if account.er_email_contact_code? && !ticket_creation_failure_notify_email?
              return
            end
            if strategy_klass.fetch(:check_duplicate_email?, from: from_email[:email], to_emails: [to_email[:email], parse_to_emails.first], subject: params[:subject], message_id: message_id, email_handler_object: self)
              email_processing_log("Duplicate Email!", to_email[:email])
              return
            end

            # global domain context set
            if strategy_klass.fetch(:global_context?, current_context: current_context)
              set_context_based_on_msp
              email_processing_log(self.class::LOGS[:inactive_workspace]) and return if @email_config.workspace.inactive?
            end

            # from_email domain validtion
            if strategy_klass.fetch(:validate_from_email_domain?)
              email_processing_log(self.class::LOGS[:not_allowed_domain]) and return unless from_email_domain_in_allowed_set?(current_context)
            end

            # user validation
            user = get_user(account, from_email, email_config)
            if user.nil?
              email_processing_log("User creation Error!", to_email[:email])
              send_contact_code_notification(:invalid_domain, {acc_id: account.id, ws_id: current_context.try(:display_id), sender_email: from_email[:email], portal_email: email_config.reply_email }) if account.er_email_contact_code? && !ticket_creation_failure_notify_email? && !has_valid_domain?(from_email[:email], account)
              return
            end
            truncate_large_email
            sanitize_content if (params[:sanitize_done].nil? or params[:sanitize_done].eql?('false'))
            add_to_or_create_ticket(account, from_email, to_email, user, email_config)
          end
          if ((to_email[:email] == kbase_email) || (parse_cc_email && parse_cc_email.include?(kbase_email)))
            if strategy_klass.fetch(:check_duplicate_email?, from: from_email[:email], to_emails: [to_email[:email], parse_to_emails.first], subject: params[:subject], message_id: message_id, type: KBASE, email_handler_object: self)
              email_processing_log("Duplicate Email!", to_email[:email])
              return
            end
            user ||= get_user(account, from_email, email_config)
            create_article(account,user.id) if user
          end
        end
      end

      private

      def fetch_account_and_parse_params(&block)
        Account.reset_current
        Portal.reset_current
        self.to_email = parse_to_email
        shardmapping = ShardMapping.fetch_by_domain(to_email[:domain])
        return unless shardmapping.present?
        Sharding.run_on_shard(shardmapping.shard_name) do
          self.account = Account.fetch_by_full_domain(to_email[:domain])
          skip_process_email(account) and return if account.nil? || !account.active?
          account.make_current
          # email_spam_watcher_counter(account) if params[:spamCheckDone] == false  will be needed if spam check fails in service side
          TimeZone.set_time_zone
          @email_config = account.email_configs.find_by(to_email: to_email[:email])
          workspace = current_context
          self.from_email = get_from_email(account, workspace)
          email_processing_log("No From Email found!", to_email[:email]) and return if from_email.nil?
          return if is_blocked_user?
          yield
        end
      end

      #moving this here from email_service_controller since current account is necessary for getting user_for_email
      def is_blocked_user?
        blocked = false
        if params[:from].nil?
           email_processing_log("No user found since from email is not present!", to_email[:email])
          return true
        end
        email = get_user_from_email(params[:from])
        user = account.user_emails.user_for_email(email)
        if (!user.nil? and user.blocked?)
          email_processing_log("User is blocked!, account_id: #{account.id}")
          blocked = true
        end
        blocked
      end

      def skip_process_email account
        if account.nil?
          email_processing_log "Account is nil"
        elsif !account.active?
          email_processing_log "Account is not active"
        else
          email_processing_log "Invalid Account"
        end
      end

      def from_email_domain_in_allowed_set?(workspace)
        ws = reset_context || workspace
        return true if ws.primary? || requester_obj.present?
        return true if reset_context && util_klass.exactly_one_workspace_without_permissible_domain?
        ws.email_domains.include?(from_email[:domain])
      end

      def requester_obj
        @requester_obj ||= account.user_emails.user_for_email(from_email[:email])
      end

      def sanitize_content
          # Workaround for params[:html] containing empty tags
        OpenTelemetry.tracer_provider.tracer.in_span("Custom/Helpdesk::IncomingEmailHandler/sanitize") do
          #need to format this code --Suman
          if sanitized_html_content.blank? && params[:text].present?
            email_cmds_regex = get_email_cmd_regex(account) 
            params[:html] = run_with_timeout(HtmlSanitizerTimeoutError) {
              body_html_with_formatting(params[:text],email_cmds_regex)
            }
          end
        end
      end

      def sanitized_html_content
        if params[:text].blank?
          sanitized_html = sanitize_html_content
          params[:text] = sanitized_html
        end
        return sanitized_html || params[:html]
      rescue SystemStackError => e
        Rails.logger.debug "ProcessEmail :: Error during html sanitize #{e.backtrace}"
        NewRelic::Agent.notice_error(e)
      rescue => e
        email_processing_log "Exception while getting sanitize_html_content, message :#{e.message} - #{e.backtrace}"
      end

      def sanitize_html_content
        run_with_timeout(HtmlSanitizerTimeoutError) { Helpdesk::HtmlSanitizer.plain(params[:html]) }
      end

      def truncate_large_email
        begin
          Timeout.timeout(LARGE_TEXT_TIMEOUT) do
            if(params[:text].nil? || params[:text].empty?) 
              if params[:html].size < MAXIMUM_CONTENT_LIMIT
                params[:text] = Helpdesk::HtmlSanitizer.plain(params[:html])
              else
                email_processing_log "Content exceeding maximum content limit #{MAXIMUM_CONTENT_LIMIT} . "
                params[:text] = Helpdesk::HtmlSanitizer.plain(truncate(params[:html], length: MAXIMUM_CONTENT_LIMIT))
              end
            end
          end
          return params[:text]
        rescue SystemStackError => e
          result = handle_system_stack_error e
          return result
        rescue => e
          email_processing_log "Exception while getting text_part , message :#{e.message} - #{e.backtrace}"
        end
        params[:text] = ""
      end

      def get_from_email(account, workspace)
        from_email = parse_from_email(account, workspace)
        return nil if from_email.nil?
        if (from_email[:email] =~ EMAIL_VALIDATOR).nil?
          envelope_from_email = parse_email JSON.parse(params[:envelope])["from"]
          if (envelope_from_email[:email] =~ EMAIL_VALIDATOR).nil?
            email_processing_log("Invalid From email - #{from_email[:email]}") and return
          else
            from_email = envelope_from_email
          end
        end
        from_email
      end

      def parse_from_email(account, workspace)
        f_email = account.er_parse_with_improved_regex? ? parse_with_improved_regex(params[:from]) : parse_email(params[:from])
        return f_email unless workspace.reply_to_based_tickets_enabled? or invalid_from_email?(f_email)
        reply_to_email = parse_email(params[:reply_to])
        return (reply_to_email[:email].blank? ? f_email : reply_to_email)
      end

      def parse_with_improved_regex(from)
        parsed_email = if from =~ /"?(.+)"?\s+<(.+)>/
           { name: $1.tr('"', ''), email: $2 }
        elsif from =~ /<(.+?)>/
          { name: "", email: $1 }
        elsif from =~ EMAIL_REGEX
          { name: "", email: $1 }
        else
          { name: "", email: from }
        end
        parse_email_components(parsed_email, from)

      end

      def invalid_from_email? f_email
        f_email[:email] =~ /(noreply)|(no-reply)/i or f_email[:email].blank?
      end

      def parse_to_email
        envelope = params[:envelope]
        unless envelope.nil?
          envelope_to = (ActiveSupport::JSON.decode envelope)['to']
          return parse_email envelope_to.first unless (envelope_to.nil? || envelope_to.empty?)
        end

        parse_email params[:to]
      end

      def parse_to_emails
        @parse_to_emails ||= fetch_valid_emails params[:to]
      end

      def parse_cc_email
        cc_array = []
        unless params[:cc].nil?
          cc_array = get_email_array params[:cc]
        end
        cc_array.concat(additional_emails || [])
        return cc_array.compact.map{|i| i.downcase}.uniq
      end

      def parse_email(email_text)
        parsed_email = parse_email_text(email_text)
        parse_email_components(parsed_email, email_text)
      end

      def parse_email_components(parsed_email, email_text)
        name = parsed_email[:name]
        email = parsed_email[:email]
        if(email && (email =~ EMAIL_REGEX))
          email = $1
        elsif email_text =~ EMAIL_REGEX
          email = $1
        end
        name ||= ""
        domain = (/@(.+)/).match(email).to_a[1]
        {name: name, email: email, domain: domain}
      end

      def get_user(account, from_email, email_config, force_create=false)
        user = account.user_emails.user_for_email(from_email[:email])
        if user && strategy_klass.fetch(:validate_belongs_to_workspace?, workspace: current_context)
          email_processing_log(self.class::LOGS[:user_does_not_belong_to_client]) and return unless user.belongs_to_workspace?(current_context)
        end
        unless user
          begin
            if force_create || has_valid_domain?(from_email[:email], account)
              language = (account.features_included?(:dynamic_content)) ? nil : account.language
              workspace = (@reset_context || current_context)
              portal = get_portal account,email_config
              user_params = {
                email: from_email[:email],
                name: from_email[:name],
                helpdesk_agent: false,
                language: language,
                created_from_email: true
              }
              user_params[:workspace_users_attributes] = { workspace_id: workspace.display_id.to_s } if strategy_klass.fetch(:assign_user_to_workspace?)

              user = UserCreateService.new({user_params: user_params, portal: portal, email_config: email_config, portal_selection: { strategy: :workspace, workspace_id: workspace.display_id.to_s }}).call
              raise if user.nil?
              # detect user language if params[:text] is present
              SidekiqWorker.enqueue_at(1.minute.from_now, Workers::DetectUsersLanguage, {user_id: user.id, text: text_for_detection,
               account_id: account.id}) if params[:text].present? and language.nil? and user
              SpamWatcher::Analyser.email_user_creation_tracker(account) if Rails.env.production?
            end
          rescue Exception => e
            Rails.logger.error("Exception while creating user :: #{e}")
            return
          end
        end
        email_processing_log("User is been blocked!", to_email[:email]) and return if user and user.blocked?
        email_processing_log("Blank User!", to_email[:email]) and return if (user.blank? && !account.restricted_helpdesk?)
        set_current_user(user)
        user
      end

      def get_portal account,email_config
        (email_config && email_config.department) ? email_config.department.portal : account.main_portal_from_cache
      end

      def set_current_user(user)
        user.make_current if user.present?
      end

      def text_for_detection
        text = params[:text][0..200]
        text.squish.split.first(15).join(" ")
      end

      def get_envelope_to
        envelope = params[:envelope]
        envelope_to = envelope.nil? ? [] : (ActiveSupport::JSON.decode envelope)['to']
        envelope_to
      end

      def body_html_with_formatting(body,email_cmds_regex)
        body = body.gsub(email_cmds_regex,'<notextile>\0</notextile>')
        to_html = text_to_html(body)
        body_html = auto_link(to_html) { |text| truncate(text, :length => 100) }
        white_list(body_html)
      end

      def text_to_html(body)
        result_string = body.gsub(TEXT_HTML_MATCHER,TEXT_HTML_MAPPING)
        "<p>" + result_string + "</p>"
      end

      def collab_email_reply?
        email_subject = params[:subject]
        COLLAB_STR_ARRAY.any? { |s| email_subject.include?(s) } ? true : false
      end

      def current_context
        email_config.present? ? email_config.workspace : strategy_klass.fetch(:default_workspace)
      end

      # TO skip all internal emails for ticket creation failure notifications based on the message ID domain.
      def ticket_creation_failure_notify_email?
        ticket_failure_email = message_id && message_id.include?(MailboxConstants::EMAIL_TICKET_CREATION_FAILURE_NOTIF_DOMAIN)
        Rails.logger.info('Skipped notification email for ticket creation failure') if ticket_failure_email
        ticket_failure_email
      end

      def handle_system_stack_error e
        Rails.logger.info "Error during html sanitize : #{e.message}, #{e.backtrace}"
        account = Account.current
        email_cmds_regex = get_email_cmd_regex(account) 
        result = ((params[:text].nil? || params[:text].empty?) ? "" : body_html_with_formatting(params[:text],email_cmds_regex)) 
        result = "<br><p style=\"color:#FF2625;\"><b> *** Warning: This email might have some content missing. Please open the attached file original_email.html to see the entire message. *** </b></p><br>" + result
        original_email_content = StringIO.new(params[:html])
        original_email_content.class.class_eval { attr_accessor :original_filename, :content_type }
        original_email_content.content_type = "text/html"
        original_email_content.original_filename = "original_email.html"
        params[:attachments] = params[:attachments] + 1
        params["attachment#{params[:attachments]}"] = original_email_content
        result
      end

      def strategy_klass
        WorkspaceStrategies::Helpers::EmailTicket
      end
    end
  end
end