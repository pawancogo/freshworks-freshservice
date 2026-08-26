# frozen_string_literal: true
module Cmdb::ApplicationInstallationDestroyHelper
  def bulk_delete_installations(conditions)
    @central_properties = {}
    Cmdb::ApplicationInstallation.where(conditions).find_in_batches(batch_size: 500) do |app_installations|
      app_installation_ids = app_installations.map(&:id)
      app_ids = app_installations.pluck(:application_id).uniq
      collect_central_properties(app_installations)
      Cmdb::ApplicationInstallation.where(id: app_installation_ids).delete_all
      push_deleted_app_installations_to_central(app_installation_ids)
      update_installations_count_for_app_ids(app_ids)
      @central_properties.clear
    end
  end

  private

  def collect_central_properties(app_installations)
    app_installations.each do |app_installation|
      app_installation.raw_sql_action = 'destroy'
      app_installation.set_actor
      @central_properties["central_payload_#{app_installation.id}"] = app_installation.collect_properties_v2
      @central_properties["central_payload_#{app_installation.id}"].merge!(event_uuid: app_installation.event_uuid || app_installation.generate_event_id)
    end
  end

  def push_deleted_app_installations_to_central(app_installation_ids)
    app_installation_ids.each do |app_installation_id|
      begin
        central_push_obj = FreshpipeServices::PushToCentral.new(nil)
        central_payload = @central_properties["central_payload_#{app_installation_id}"]
        central_push_obj.perform(central_payload.deep_symbolize_keys!)
      rescue => e
        Rails.logger.error "Error in pushing application_installations destroy record to central for record_id: #{app_installation_id} of account - #{Account.current.id} : #{e} - #{e.backtrace.join("\n")}"
      end
    end
  end

  def update_installations_count_for_app_ids(app_ids)
    Cmdb::Application.where(id: app_ids).find_each do |app|
      app.update_installations_count(false)
    end
  end
end
