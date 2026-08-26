# frozen_string_literal: true
module EmailFailureConstants
  FAILURE_EVENTS = [:dropped, :bounce, :bounced]

  DROPPED_CATEGORY = {
    'FW.SMTP.OUT.6.002' => 'invalid_email_dropped', 'FW.SMTP.OUT.6.003' => 'policy_violation', 'FW.SMTP.OUT.6.004' => 'missing_dns_dropped',
    'FW.SMTP.OUT.6.005' => 'recipient_limit_exceeded'
  }

  BOUNCED_CATEGORY = {
    'FW.SMTP.OUT.5.001' => 'email_server_unavailable', 'FW.SMTP.OUT.5.002' => 'server_limit_exceeded', 'FW.SMTP.OUT.5.003' => 'invalid_email_bounced', 'FW.SMTP.OUT.5.004' => 'restricted_access',
    'FW.SMTP.OUT.5.005' => 'domain_blocked', 'FW.SMTP.OUT.5.006' => 'mailbox_disabled', 'FW.SMTP.OUT.5.007' => 'missing_dkim', 'FW.SMTP.OUT.5.008' => 'mailbox_full',
    'FW.SMTP.OUT.5.009' => 'missing_dns_bounced', 'FW.SMTP.OUT.5.010' => 'security_policy', 'FW.SMTP.OUT.5.011' => 'mailbox_limit_exceeded', 'FW.SMTP.OUT.5.012' => 'email_retries_exhausted'
  }

  FAILURE_INTERNAL_CODE_KEYS = DROPPED_CATEGORY.keys + BOUNCED_CATEGORY.keys
  MANDATORY_FIELDS = %i(ticket_id note_id to_email email_type event smtp-id internal_code)

  NOTIFICATION_EMAIL_FAILURE_TYPES = %w(new_ticket new_ticket_cc ticket_resolved ticket_closed ticket_assigned_to_group ticket_assigned_to_agent commented_by_agent public_note_cc added_as_watcher removed_as_watcher replied_by_requester service_request_approval service_request_approved_or_rejected requested_item_stage_change ticket_unattended_in_group first_response_sla_violation resolution_time_sla_violation)
  CONVERSATION_EMAIL_FAILURE_TYPES = %w(reply forward note_added_notification_for_tickets)
  FS_INTERNAL_EMAILS = %w(andrea@freshservice.com rachel@freshservice.com jack@freshservice.com)

  # When set on outgoing email, pipeline should echo in failure webhook so we skip creating OEF / triggering workflow.
  EMAIL_CONTEXT_HEADER = 'X-EMAIL-CONTEXT'
  EMAIL_CONTEXT_PAYLOAD_KEY = 'email_context'
end
