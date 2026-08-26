# frozen_string_literal: true

class ContactImportController < ImportController
  skip_before_action :load_object, only: [:import_status, :sample_csv, :map_fields, :enqueue_job]

  private

  def additional_fields
    [{
       name: 'extn',
       label: I18n.t('itil.requester_import.extn'),
       required: false,
     }]
  end

  def contact_fields
    Current.original_user ? current_account.contact_form.contact_fields : User.current.editable_contact_fields
  end

  def header_fields
    transform_form_fields.map { |field| field[:label] }
  end

  def import_module
    'contact'
  end

  def import_scoper
    current_account.users_import
  end

  def load_redis_key
    Redis::RedisKeys::CONTACT_IMPORT % { account_id: current_account.id }
  end

  def transform_form_fields
    header_fields = []
    strategic_import_fields = WorkspaceStrategies::Helpers::Contact.fetch('import_fields')
    strategic_import_fields.each do |field|
      header_fields << field
    end
    contact_fields.each do |field|
      is_email = (field.name == 'email')
      header_fields << { name: field.name, label: is_email ? I18n.t('ticket_fields.fields.primary_email') : field.label, required: (field.required_for_agent || field.editable_in_signup) }
      header_fields << { name: 'secondary_emails', label: I18n.t('itil.requester_import.secondary_emails'), required: false } if is_email
    end
    additional_fields.each do |field|
      header_fields << field
    end
    header_fields.flatten
  end

  def build_import_params
    {
      account_id: current_account.id,
      email: current_user.email,
      type: 'contact',
      redis_key: load_redis_key,
      customers: {
        file_name: @file_name,
        file_location: @file_location,
        fields:  @field_params,
      }
    }
  end

  def save_new_import
    current_account.create_users_import({source: Admin::DataImport::IMPORT_TYPE[:contact]})
  end

  def worker_job_class
    Import::Contact
  end
end
