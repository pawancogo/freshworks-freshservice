# frozen_string_literal: true

module Helpdesk
  class PostIncidentReportTemplate < ApplicationRecord
    include ::InstanceManagementConcerns::ApiNameGenerator
    include ::InstanceManagement::ConfigurationConcern

    # belongs to associations
    belongs_to_account

    populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

    belongs_to :workspace, primary_key: :display_id, inverse_of: :post_incident_report_templates

    belongs_to :user, foreign_key: :created_by, inverse_of: :post_incident_report_templates

    has_many :post_incident_reports, inverse_of: :post_incident_report_template, dependent: :nullify

    scope :primary_template, -> { find_by(primary: true) }

    enum state: { inactive: 0, active: 1 }
    alias_attribute :title, :name

    # Sanitizations
    xss_sanitize only: [:name, :template_data], plain_sanitizer: [:name], article_sanitizer: [:template_data]

    # validations
    validates_presence_of :name, :template_data
    validates_uniqueness_of :name, scope: [:account_id, :workspace_id], case_sensitive: false, conditions: -> { where(deleted: false) }

    # callbacks
    after_commit :nullify_pir, on: :update, if: -> { saved_change_to_deleted? && deleted }

    def api_name_scoper
      Workspace.current.post_incident_report_templates.where(deleted: false)
    end

    def related_incident_enabled?
      is_related_incident_enabled.to_i == 1
    end

    def primary?
      primary.to_i == 1
    end

    private

    def nullify_pir
      SidekiqWorker.enqueue(::Ticket::PostIncidentReport::UpdateWorker, current_user_id: User.current.id, template_id: id, workspace_id: workspace_id, params: { post_incident_report_template_id: nil })
    end
  end
end
