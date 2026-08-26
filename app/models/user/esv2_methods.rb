# encoding: utf-8
class User
  module Esv2Methods
     extend ActiveSupport::Concern

  # Custom json used by ES v2
  #
  def to_esv2_json
    as_json({
                root: false,
                tailored_json: true,
                only: [:account_id, :created_at, :deleted, :description, :helpdesk_agent, :job_title, :mobile, :name, :phone, :updated_at, :user_role, :location_id, :time_zone, :language],
                methods: [:department_names, :domain_name, :emails, :phone_stripped, :mobile_stripped, :department_ids, :requester_group_ids, :first_name, :last_name, :reporting_manager_id, :workspace_ids] + ([:belongs_to_workspace_ids, :belongs_to_workspace_names, :belongs_to_workspace_statuses, :location_name])
            }, true).merge(esv2_custom_name_attributes).merge(esv2_custom_attributes).to_json
  end

  def phone_stripped
    self.phone&.gsub(/[^\d]/, '')
  end

  def mobile_stripped
    self.mobile&.gsub(/[^\d]/, '')
  end

  def belongs_to_workspace_ids
    workspace_users.pluck(:workspace_id)
  end

  def belongs_to_workspace_names
    member_workspaces.pluck(:name)
  end

  def belongs_to_workspace_statuses
    member_workspaces.pluck(:state)
  end

  def location_name
    get_location_name
  end

  # V2 columns to be observed for changes
  #
  def esv2_columns
    # :long_uc01 stored in contact_field_data but not fetch via esv2_contact_field_data_columns as it is mostly fetched for only custom fields
    @@esv2_columns ||= [:deleted, :description, :email, :helpdesk_agent, :job_title, :mobile, :name, ::User.last_name, :phone, :location_id, :time_zone, :language, :long_uc01].concat(esv2_contact_field_data_columns)
  end

  # V2 custom field columns
  #
  def esv2_contact_field_data_columns
    @@esv2_contact_field_data_columns ||= ::ContactFieldData.column_names.select {
        |column_name| column_name =~ /^cf_/
    }.map(&:to_sym)
  end

  # Flexifield denormalized
  #
  def esv2_custom_attributes
    custom_attributes = flexifield.as_json(root: false, only: esv2_contact_field_data_columns)
    # Merge 'cf_text_blob' keys into the main hash and remove the original entry
    custom_attributes.merge!(custom_attributes.delete('cf_text_blob')) if custom_attributes['cf_text_blob'].present?
    custom_attributes
  end

  def emails
    user_emails.pluck(:email)
  end

  # Custom Names in ES mappings
  #
  def esv2_custom_name_attributes
    {
      'agent_group_ids' => group_ids,
      'primary_email' => email
    }
  end

  private

  def es_index_fields_changed?
    (@all_changes.keys & esv2_columns).any?
  end
  end
end
