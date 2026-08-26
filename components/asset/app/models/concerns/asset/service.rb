# frozen_string_literal: true
module Asset
  module Service
    extend ActiveSupport::Concern

    included do
      # For Impacted Services in Change.
      has_many :cmdb_impacted_service_requests, -> { impacted_service_requests }, class_name: 'Cmdb::Request', foreign_key: :item_id, dependent: :destroy, inverse_of: :item
      has_many :service_impacted_tickets, class_name: 'Helpdesk::Ticket', through: :cmdb_impacted_service_requests, source: :requestable, source_type: 'Helpdesk::Ticket'
      has_many :service_impacted_changes, class_name: 'Itil::Change', through: :cmdb_impacted_service_requests, source: :requestable, source_type: 'Itil::Change'

      scope :services, -> { where(roots_ref_id: ::Cmdb::CmdbConstants::CI_TYPES[:services]) }
      scope :active_services, -> { active.includes(:cmdb_ci_level_0_field) }

      after_update :submit_service_mtool_delink_job, unless: :from_services

      before_save :update_cycle_meta, if: :health_status_changed?

      before_destroy :initialize_meta, if: :services?

      store_accessor :meta, :health_downtime, :health_cycle_uuid

      attr_accessor :event_information
    end

    def health
      cmdb_ci_level_0_field&.public_send(::Cmdb::CiLevel_0Field.health_field) if services?
    end

    def health_name
      I18n.t("ci_type_fields.health.#{::Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS.key(health)}") # used for Ci Export
    end

    def services_fields(type_fields_hash)
      type_fields_hash["health_#{::Cmdb::CiType.services.id}"] = ::Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY[health]&.titleize
    end

    def service_aware?
      services? && account.features_included?(:service_awareness)
    end

    def submit_service_mtool_delink_job
      return unless account.has_features?(%i[alert_management service_awareness])
      return unless (saved_change_to_deleted? && services? && deleted) || (saved_change_to_ci_type_id? && roots_ref_id_before_last_save == ::Cmdb::CmdbConstants::CI_TYPES[:services] && roots_ref_id != ::Cmdb::CmdbConstants::CI_TYPES[:services])
      Ams::DelinkIntegrations.enqueue({ asset_id: display_id })
    end

    def health_status_changed?
      service_aware? &&
      level_field_attributes &&
      level_field_attributes["health_#{::Cmdb::CiType.services.id}"] &&
      (health_changed? || new_record_required_health_status?)
    end

    def health_changed?
      health != level_field_attributes["health_#{::Cmdb::CiType.services.id}"]
    end

    def new_record_required_health_status?
      (new_record? && level_field_health_needs_attention?)
    end

    def previous_health_downtime
      self.health_downtime || (@central_changes&.dig(:meta) && @central_changes&.dig(:meta)[0] && @central_changes&.dig(:meta)[0]['health_downtime'])
    end

    def health_status_cycle_uuid
      return unless services?

      self.health_cycle_uuid || (@central_changes&.dig(:meta) && @central_changes&.dig(:meta)[0] && @central_changes&.dig(:meta)[0]['health_cycle_uuid'])
    end

    def health_up_time
      Time.zone.now if health == ::Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational]
    end

    def update_cycle_meta
      if level_field_health_operational?
        self.meta&.delete('health_downtime')
        self.meta&.delete('health_cycle_uuid')
      else
        self.health_downtime = Time.zone.now
        self.health_cycle_uuid = SecureRandom.uuid
      end
    end

    def initialize_meta
      self.meta ||= {}
    end

    ::Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS.each do |health_name, value|
      define_method("#{health_name}?") do
        health == value
      end
    end

    private

    ::Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS.each do |health_name, value|
      define_method("level_field_health_#{health_name}?") do
        !!(level_field_attributes && level_field_attributes["health_#{::Cmdb::CiType.services.id}"].to_i == value)
      end
    end
  end
end
