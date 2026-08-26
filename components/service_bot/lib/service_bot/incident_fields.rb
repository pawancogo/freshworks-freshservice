# frozen_string_literal: true

class ServiceBot::IncidentFields
  # Handling for only mandatory fields added.
  def initialize(requester_scope: nil, skipped_fields: [], default_fields: [], channel: nil)
    @skipped_fields = skipped_fields
    @requester_scope = requester_scope.nil? ? User.current.customer? : requester_scope
    @default_fields = default_fields
    @account = Account.current
    @channel = channel
  end

  def call
    ticket_fields.select { |field| servicebot_field?(field) }
  end

  private

  def ticket_fields
    if ((@channel.in?([:msteams, :ms_teams]) && @account.msteams_v2_account?) || @channel.eql?(:slack)) && Workspace.current
      Workspace.current.active_ticket_fields_from_cache
    else
      Workspace.primary_workspace.active_ticket_fields_from_cache
    end
  end

  def servicebot_field?(field)
    @default_fields.include?(field.field_type.to_sym) || (mandatory_field?(field) && non_skipped_field?(field) && !child_section_field?(field))
  end

  def mandatory_field?(field)
    @requester_scope ? field.required_in_portal : field.required
  end

  def non_skipped_field?(field)
    @skipped_fields.exclude?(field.field_type.to_sym)
  end

  def child_section_field?(field)
    field.section_field?
  end
end
