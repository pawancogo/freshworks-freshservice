# frozen_string_literal: true

class ServiceCatalogReferenceFormSeed < BaseWorker
  sidekiq_options queue: :reference_form_seed, retry: 3

  def perform(args)
    Account.current.workspaces.each do |workspace|
      next if workspace.global? || workspace.deleted? || workspace.service_catalog_reference_form.present?
      begin
        service_catalog_reference_form = workspace.build_service_catalog_reference_form(name: "wrkspace_#{workspace.display_id}_service_catalog_reference_form", active: true)
        service_catalog_reference_form.save!
      rescue => e
        NewRelic::Agent.notice_error(e, custom_params:
          { description: "Error creating service catalog reference form for workspace with id = #{workspace.display_id}",
            form_errors: service_catalog_reference_form&.errors&.messages.to_s })
      end
    end
  end
end
