# frozen_string_literal: true
module BulkImportConcern
  extend ::ActiveSupport::Concern
  MAX_TIMEOUT_FOR_ATTACHMENT = 30 # secs
  BULK_API_ACTION_METHOD_MAPPING = {
    'create' => 'POST',
    'update' => 'PUT'
  }.freeze # delete (DELETE) to be supported for bulk API in future
  BULK_API_METHOD_ACTION_MAPPING = BULK_API_ACTION_METHOD_MAPPING.invert.freeze

  def set_current_context(workspace_id)
    @current_context ||= begin
      ::Account.current.workspaces_from_cache_by_display_ids.fetch(workspace_id.to_i, ::Account.current.workspaces_from_cache_by_display_ids[::Workspace.primary_workspace_display_id]).make_current
    end
  end

  def extract_and_remove_attachments(record_data)
    # Accept both symbol and string keys; record_data is often symbolized upstream
    if record_data.respond_to?(:delete)
      @attachment_urls = (record_data.delete(:attachments) || record_data.delete('attachments'))&.to_a
    else
      @attachment_urls = nil
    end
  end

  def send_to_esv2_and_central(item)
    item.event_uuid = item.generate_event_id
    item.update_es_index
    item.safe_send(:push_to_central_v2)
  end

  def execute_bulk_action
    # Execute bulk action with callbacks
    # Note: For requesters, the active attribute will not be set to true even if it is passed as true.
    # This is because the active flag is explicitly set to false during FreshID profile sync, based on primary email verification for the created user.
    # Ref: app/models/user/freshid_methods.rb#assign_freshid_attributes_to_user
    run_callbacks(:process_action) do
      send(@bulk_action_name)
    end
  end

  def prepare_bulk_action_environment(account_id, user_id, record_data)
    @current_account = ::Account.current || ::Account.fetch_by_id(account_id).make_current
    set_current_context(record_data['workspace_id'])
    # The api_key (single_access_token) passed in the API request will got deleted after the Authentication inside the api_current_user (in ApiApplicationController) before entering into bulk endpoint
    # We're invoking all callbacks of create method (via "run_callbacks :process_action" and "initialize_params"), before/around/after actions will get executed in order.
    # And some of the actions and validation services require current_user to be set but neither User.current nor current_user will be NIL
    # Due to clearance of thread variables and user-sessions once the flow crosses BulkImportProcessor
    # So, the user_id is passed all the way into BulkApiTicketsController and we're setting both current_user and User.current to avoid redundant declaration
    @current_user = ::User.current || (::User.current = @current_account.technicians.find_by(id: user_id))
    initialize_request_and_response("/api/v2/#{@entity_type}s/bulk")
    initialize_params(record_data)
  end

  def initialize_request_and_response(path)
    env = ::Rack::MockRequest.env_for(path, method: bulk_action_method, 'HTTP_HOST' => ::Account.current.full_domain, 'HTTPS' => 'on')
    @_request ||= ::ActionDispatch::Request.new(env)
    @_response ||= ::ActionDispatch::Response.new
  end

  # Allow callers to add extra controller params (e.g., id: @ticket_id)
  # nscname is the singularized controller path(api_agent/api_contact) used to access auto-wrapped params by Rails
  # nscname is used to set nscname values for user and group APIs
  def initialize_params(record_data, extra_params = {})
    params_hash_data = {
      action: @bulk_action_name.to_sym,
      controller: parent_controller,
      partner_migration: true
    }.merge(extra_params || {})

    params_hash_data[cname] = ::ActionController::Parameters
                                .new(params_hash(record_data))
    params_hash_data[nscname] = params_hash_data[cname] if admin_module?
    @_params = ::ActionController::Parameters.new(params_hash_data)
    @_params[cname].permit(*accessible_permit_keys)
  end

  # Override this method in the controller to return true if the entity is an admin module (e.g., agent, requester, group)
  def admin_module?
    false
  end

  def handle_attachments(record, result)
    attachments_errors = store_attachments(record, result)
    return if attachments_errors.blank?

    result[:errors] = [
      {
        code: 'attachment_creation_failed',
        errors: attachments_errors
      }
    ]
  end

  def parent_class
    self.class.superclass.name.constantize rescue ::Ticket::TicketsController
  end

  def parent_controller
    parent_class.controller_path
  end

  def store_attachments(item, result)
    return [] if @attachment_urls.blank?
    errors = []
    @attachment_urls.each do |attach_url|
      begin
        ::Timeout.timeout(MAX_TIMEOUT_FOR_ATTACHMENT) do
          @file = ::RemoteFile.new(attach_url)
        rescue ::URI::InvalidURIError # If bad URI(is not URI?)
          attach_url = ::Addressable::URI.parse(::Addressable::URI.encode(attach_url))
          @file = ::RemoteFile.new(attach_url)
        end
        attachment = item.attachments.build({
          content: @file,
          description: 'Bulk API Attachment',
          created_at: ::Time.zone.now.utc.to_datetime,
          account_id: item.account_id
        })
        attachment.save!
        send_to_esv2_and_central(item)
      rescue => e
        errors << {
          identifier: attach_url,
          message: e.message
        }
        ::Rails.logger.info("Attachment creation failed during bulk API creation for ticket - #{item.display_id} with url - #{attach_url} due to #{e.message}")
      end
    end
    errors
  end

  def bulk_action_method
    BULK_API_ACTION_METHOD_MAPPING[@bulk_action_name] || raise(::ArgumentError, "Invalid action name for bulk API: #{@bulk_action_name}")
  end

  def build_result(response_body, record_id, status)
    result = { id: record_id }
    return result if status.to_s.match?(/^2\d{2}$/)

    if response_body['errors'].present?
      failure_suffix = (@bulk_action_name == 'update') ? 'update_failed' : 'creation_failed'
      result[:errors] = [
        {
          code: "#{@entity_type}_#{failure_suffix}",
          errors: response_body['errors']
        }
      ]
    elsif response_body['message'].present?
      raise ::ArgumentError, response_body['message']
    end

    result
  end

  def process_result
    response_body = parse_json(response.body)
    record_id = get_record_id(response_body)
    ::Rails.logger.info("BulkApi#{@entity_type.capitalize} API Response: status=#{response.status}, record_id=#{record_id}")
    build_result(response_body, record_id, response.status)
  end

  def get_record_id(response_body) # For agents, user_id will be returned.
    @item&.id || response_body.dig(cname, 'id')
  end

  def parse_json(body)
    return nil if body.blank?
    ::JSON.parse(body)
  rescue ::JSON::ParserError => e
    ::Rails.logger.error("JSON parsing failed: error=#{e.message}, response_body=#{body}")
    nil
  end
end
