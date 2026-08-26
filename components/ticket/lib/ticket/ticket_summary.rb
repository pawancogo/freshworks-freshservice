# frozen_string_literal: true
module Ticket
  class TicketSummary
    include Freddy::FreddyCopilotMetricsConcern
    attr_accessor :ticket, :options, :created_at_date
    def initialize(ticket:, options: {})
      @ticket = ticket
      @options = options
      @total_bytesize = 0
      @total_summary_words = 0
      @attachment_count = 0
      @is_regenerated = options[:regenerate]
      @is_native_mobile = options[:native_mobile]
      created_at_info = (options[:feature_name] == :ticket_resolution_notes || options[:summary_type] == :detailed || !@ticket.summary_info.key?(:created_at)) ? @ticket.created_at.to_s : @ticket.summary_info[:updated_at]
      @created_at_date = Time.zone.parse(created_at_info).to_fs(:db)
    end

    def summary_suggestions_for_ticket
      request_body = summary_request_body
      Rails.logger.info("summary_request_body is #{request_body}")
      return if options[:auto_resolution] && ticket.summary.blank? && request_body[:conversations].blank?
      extra_params = request_body[:context]
      extra_params.merge!({
                            regenerated: @is_regenerated,
                            initiated_by: User.current.id
                          })
      log_copilot_metrics(event_type: metrics_event_type, context_type: metrics_context_type, ticket_ids: @ticket.display_id, extra_params: extra_params)
      send_copilot_analytics(action: metrics_event_type)
      response = MlServiceProxy.new(url: request_url(:ticket_summary_suggestion_path), request_method: :post, body: request_body, additional_headers: additional_headers).call
      Rails.logger.info("response is #{response}")
      response
    end

    private

    def summary_request_body
      channel_name = Ticket::FreddyTicketConstants::RTS_CHANNEL[options[:feature_name]] % { ticket_display_id: ticket.display_id, user_id: User.current.id }
      req_body = fetch_req_body
      req_body = req_body.tap do |body|
        body[:ticket_id] = ticket.display_id
        body[:conversations] = add_conversations_content if ex_copilot_freddy_inline_image? || @total_bytesize <= Ticket::FreddyTicketConstants::SUMMARY_CONTENT_BYTESIZE
        body[:approval_info] = add_approvals_content if ticket.service_request? && (ex_copilot_freddy_inline_image? || @total_bytesize <= Ticket::FreddyTicketConstants::SUMMARY_CONTENT_BYTESIZE)
        body[:type] = Ticket::FreddyTicketConstants::SUMMARY_TYPE[options[:summary_type]]
        body[:target_lang] = Ticket::FreddyTicketConstants.target_language(options[:target_lang])
        body[:context] = { user_id: User.current.id, channel_name: channel_name, account_domain: Account.current.full_domain, ti: options[:request_id], ticket_id: ticket.display_id, context_type: Ticket::FreddyTicketConstants::CALLBACK_CONTEXT_TYPE[options[:feature_name]], auto_resolution: options[:auto_resolution], lang: body[:target_lang] , native_mobile: @is_native_mobile, internal: options[:internal] }
      end
      if ex_copilot_freddy_inline_image?
        s3_payload = req_body.merge(conversations: @s3_conversations).except(:description)
        s3_payload[:description_html] = ticket.description_html
        s3_payload[:approval_info] = @s3_approval_info if ticket.service_request?
        req_body[:context_url] = upload_payload_to_s3(s3_payload)
        log_context_url_content(req_body[:context_url])
      end
      Rails.logger.info("total_bytesize is #{@total_bytesize}")
      req_body
    end

    def fetch_req_body
      req_body = { conversations: [], approval_info: [] }
      if [:detailed, :resolution].include?(options[:summary_type]) || ticket.summary.blank?
        req_body[:subject] = ticket.subject
        remaining_bytesize = Ticket::FreddyTicketConstants::SUMMARY_CONTENT_BYTESIZE - ticket.subject.size
        req_body[:description] = extract_plain_text(ticket.description).mb_chars.limit(remaining_bytesize).to_s
        req_body[:attachments] = add_attachments(ticket) if Account.current.itsm_multimodal_feature?
        req_body[:itsm_multimodal_feature] = true if Account.current.itsm_multimodal_feature?
        content = "#{req_body[:subject]}#{req_body[:description]}"
      else
        req_body[:prev_summary] = extract_plain_text(ticket.summary).mb_chars.limit(Ticket::FreddyTicketConstants::SUMMARY_CONTENT_BYTESIZE).to_s
        content = req_body[:prev_summary]
      end
      @total_bytesize += content.bytesize
      @total_summary_words += content.split.size
      req_body
    end

    def add_conversations_content
      conversations = []
      @s3_conversations = [] if ex_copilot_freddy_inline_image?
      s3_bytesize = 0 if ex_copilot_freddy_inline_image?
      page_no, limit_reached, s3_limit_reached = 1, false, false
      latest_notes = fetch_notes(page_no)
      while page_no <= latest_notes.total_pages
        body_html = note.note_body.body_html
          note_content = extract_plain_text(body_html)
          next if note_content.blank? && body_html.blank?

          base = { user_name: note.user.name, user_type: note.user.agent? ? 'agent' : 'requester', private: note.private, created_at: note.created_at.strftime('%Y-%m-%d %H:%M:%S') }
          # Try add to S3 (when flag on). If S3 limit exceeded, stop adding to S3 but continue loop to add to normal.
          if ex_copilot_freddy_inline_image?
            note_attachments = add_attachments(note) if Account.current.itsm_multimodal_feature?
            s3_entry = base.merge(body_html: body_html)
            s3_entry[:attachments] = note_attachments || [] if Account.current.itsm_multimodal_feature?
            s3_entry_size = s3_entry.to_json.bytesize
            if s3_bytesize + s3_entry_size <= Ticket::FreddyTicketConstants::S3_CONTEXT_BYTESIZE
              @s3_conversations << s3_entry
              s3_bytesize += s3_entry_size
            else
              s3_limit_reached = true
            end
          end

          # Try add to normal (request list). If normal limit exceeded, stop adding to normal but continue loop to add to S3. Stop only when both limits exceeded.
          if (@total_bytesize + note_content.bytesize) > Ticket::FreddyTicketConstants::SUMMARY_CONTENT_BYTESIZE
            limit_reached = true
            break if limit_reached && (!ex_copilot_freddy_inline_image? || s3_limit_reached)
          else
            @total_bytesize += note_content.bytesize
            @total_summary_words += note_content.split.size
            conversation = base.merge(body: note_content)
            if Account.current.itsm_multimodal_feature?
              conversation[:attachments] = ex_copilot_freddy_inline_image? ? (note_attachments || []) : add_attachments(note)
            end
            conversations << conversation
          end
        end
        break if limit_reached && (!ex_copilot_freddy_inline_image? || s3_limit_reached)
        page_no += 1
      end
      @s3_conversations = @s3_conversations.reverse if ex_copilot_freddy_inline_image?
      conversations.reverse
    end

    def fetch_notes(page_no)
      ticket.notes.conversations_for_summary.where("helpdesk_notes.created_at > '#{created_at_date}'").includes(:note_body, :user).paginate(page: page_no, per_page: 50)
    end

    def add_approvals_content
      Account.current.approvals_writes_to_service? ? new_approvals_content : old_approvals_content
    end

    def old_approvals_content
      approval_info = []
      @s3_approval_info, s3_bytesize = ex_copilot_freddy_inline_image? ? [[], 0] : [nil, nil]
      limit_reached = false
      s3_limit_reached = false
      ticket.approvals.responded_approvals.where("created_at > '#{created_at_date}'").includes(:member).find_each(batch_size: 50) do |approval|
        approval_content = extract_plain_text(approval.latest_remark.to_s)
        entry = { approver_name: approval.member.name, status: Itil::Approval::APPROVAL_TOKEN_BY_KEY[approval.approval_status].to_s, remark: approval_content }
        # Try add to S3 (when flag on). If S3 limit exceeded, stop adding to S3 but continue loop to add to normal.
        if ex_copilot_freddy_inline_image?
          entry_size = entry.to_json.bytesize
          if s3_bytesize + entry_size <= Ticket::FreddyTicketConstants::S3_CONTEXT_BYTESIZE
            @s3_approval_info << entry
            s3_bytesize += entry_size
          else
            s3_limit_reached = true
          end
        end
        # Try add to normal. If normal limit exceeded, stop adding to normal but continue loop to add to S3. Stop only when both limits exceeded.
        if (@total_bytesize + approval_content.bytesize) > Ticket::FreddyTicketConstants::SUMMARY_CONTENT_BYTESIZE
          limit_reached = true
          break if limit_reached && (!ex_copilot_freddy_inline_image? || s3_limit_reached)
        else
          @total_bytesize += approval_content.bytesize
          approval_info << entry
        end
      end
      approval_info
    end

    def new_approvals_content
      approval_info = []
      @s3_approval_info, s3_bytesize = ex_copilot_freddy_inline_image? ? [[], 0] : [nil, nil]
      # :nocov:
      approvals_resp = ::Approval::ApprovalActionService.call(params: approvals_content_req_body, action: :filter_multiple_approvals)
      # :nocov:
      page_no = 1
      content_limit_exceeded = false
      s3_limit_reached = false
      total_pages = approvals_resp.response.dig(:meta, :total_pages)
      while approvals_resp.success?
        approvals = Approval::Record::List.call(response: approvals_resp.response[:approvals])
        approvals.each do |approval|
          approval_content = extract_plain_text(approval.latest_remark.to_s)
          entry = { approver_name: approval.member.name, status: Itil::Approval::APPROVAL_TOKEN_BY_KEY[approval.approval_status].to_s, remark: approval_content }
          # Try add to S3 (when flag on). If S3 limit exceeded, stop adding to S3 but continue loop to add to normal.
          if ex_copilot_freddy_inline_image?
            entry_size = entry.to_json.bytesize
            if s3_bytesize + entry_size <= Ticket::FreddyTicketConstants::S3_CONTEXT_BYTESIZE
              @s3_approval_info << entry
              s3_bytesize += entry_size
            else
              s3_limit_reached = true
            end
          end
          # Try add to normal. If normal limit exceeded, stop adding to normal but continue loop to add to S3. Stop only when both limits exceeded.
          if (@total_bytesize + approval_content.bytesize) > Ticket::FreddyTicketConstants::SUMMARY_CONTENT_BYTESIZE
            content_limit_exceeded = true
            break if content_limit_exceeded && (!ex_copilot_freddy_inline_image? || s3_limit_reached)
          else
            @total_bytesize += approval_content.bytesize
            approval_info << entry
          end
        end
        page_no += 1
        break if (content_limit_exceeded && (!ex_copilot_freddy_inline_image? || s3_limit_reached)) || (page_no > total_pages)
        req_body = approvals_content_req_body.merge(paginate_params: { page: page_no, per_page: 50 })
        # :nocov:
        approvals_resp = ::Approval::ApprovalActionService.call(params: req_body, action: :filter_multiple_approvals)
        # :nocov:
      end
      approval_info
    end

    def approvals_content_req_body
      @approvals_content_req_body ||= begin
        {
          scopes: [
            {
              name: 'approvals_by_approvable',
              arguments: {
                approvable_id: ticket.id,
                approvable_type: ticket.class.name
              }
            },
            {
              name: 'responded_approvals',
              arguments: {}
            },
            {
              name: 'conditions_by_and_operator',
              arguments: {
                conditions: [{ attribute_name: 'created_at', value: created_at_date, symbol: 'gt' }]
              }
            }
          ],
          paginate_params: {
            page: 1,
            per_page: 50
          }
        }
      end
    end

    def extract_plain_text(content)
      Helpdesk::HtmlSanitizer.plain(content).squish
    rescue
      trimmed_content = content.byteslice(0, Ticket::FreddyTicketConstants::SUMMARY_CONTENT_BYTESIZE)
      Helpdesk::HtmlSanitizer.plain(trimmed_content).squish
    end

    def request_url(api_type)
      "#{MlServiceConfig[:ml_base_path]}#{MlServiceConfig[:freddy_advice][api_type]}"
    end

    def additional_headers
      {'account-id' => Account.current.id}
    end

    def send_copilot_analytics(action:)
      Freddy::CopilotReportsGenerate.new(params: {
        action: action,
        context_type: metrics_context_type,
        ticket_id: @ticket.display_id,
        user_id: User.current.id
      }).call
    end

    def metrics_context_type
      (options[:feature_name] == :ticket_resolution_notes) ? 'ticket_resolution_notes' : 'ticket_summary'
    end

    def metrics_event_type
      (options[:feature_name] == :ticket_resolution_notes) ? 'resolution_notes_usage' : 'ticket_summary_usage'
    end

    def add_attachments(model)
      Rails.logger.info("model is #{model.inspect}")
      return [] if model.attachments.blank? || @attachment_count > Ticket::FreddyTicketConstants::ATTACHMENT_LIMIT
      attachments = get_latest_attachments(model)
      Rails.logger.info("attachments is #{attachments.inspect}")
      attachments.each_with_object([]) do |attachment, attachments_to_return|
        break if @attachment_count > Ticket::FreddyTicketConstants::ATTACHMENT_LIMIT
        attachments_to_return << { id: attachment.id, url: get_presigned_url(attachment) }
        @attachment_count += 1
      end
    end

    def ex_copilot_freddy_inline_image?
      Account.current.ex_copilot_freddy_inline_image?
    end

    def upload_payload_to_s3(payload)
      bucket = S3_CONFIG[:ex_copilot_freddy_context]
      if bucket.blank?
        raise ArgumentError, "S3 bucket for Freddy context (ex_copilot_freddy_context) is not configured for #{Rails.env}. Add ex_copilot_freddy_context to config/s3.yml."
      end
      s3_path = "freddy_context/#{Account.current.id}/#{ticket.display_id}/#{options[:request_id]}.json"
      CloudAdapter::Storage.store(s3_path, payload.to_json, bucket, { content_type: 'application/json' })
      CloudAdapter::Storage.url_for(s3_path, bucket, { expires_in: 24.hours.to_i, secure: true })
    rescue => e
      NewRelic::Agent.notice_error(e, { account_id: Account.current.id, ticket_id: ticket.display_id })
      Rails.logger.error("Freddy context S3 upload failed: #{e.message}")
      raise
    end

    def log_context_url_content(context_url)
      Rails.logger.info("context_url is #{context_url}")
      return if context_url.blank?
      Rails.logger.info("Fetching context_url for verification: #{context_url}")
      response = Net::HTTP.get(URI(context_url))
      Rails.logger.info("[TicketSummary] context_url GET content (ticket_id=#{ticket.display_id}): #{response}")
    rescue => e
      Rails.logger.info("[TicketSummary] Failed to fetch context_url for verification: #{e.message}")
    end

    def attachments?
      Account.current.itsm_multimodal_feature? && @attachment_count > 0
    end

    def get_latest_attachments(model)
      model.attachments.where("content_content_type like 'image/%'").order(id: :desc).limit(20)
    end

    def get_presigned_url(attachment)
      file_path = Helpdesk::Attachment.s3_path(attachment.id, attachment.content_file_name)
      options = { expires_in: Ticket::FreddyTicketConstants::PRESIGNED_URL_EXPIRY, secure: true }
      CloudAdapter::Storage.url_for(file_path, S3_CONFIG[:bucket], options)
    end
  end
end
