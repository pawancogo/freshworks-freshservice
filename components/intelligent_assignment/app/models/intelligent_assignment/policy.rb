# frozen_string_literal: true
module IntelligentAssignment
  class Policy < ApplicationRecord
    include InstanceConfiguration::Publisher
    include ::UtilityConcerns::CentralService
    include IntelligentAssignment::CentralMethods
    enum module_type: IntelligentAssignment::Public::Constants::MODULE_TYPE
    attr_accessor :sandbox_data

    attr_accessor :frontend_positions

    self.table_name = :assignment_policies
    self.primary_key = :id
    belongs_to_account
    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :assignment_policies

    has_many :schema_less_tickets, class_name: 'Helpdesk::SchemaLessTicket', foreign_key: :long_tc08
    serialize :data, Hash
    before_create :add_position
    validates :name, uniqueness: { scope: [:account_id, :workspace_id], case_sensitive: false }
    validate :max_rules

    scope :active, -> { where(active: true, deactivated: false).order(position: :asc) }
    scope :inactive, -> { where(active: false) }
    scope :all_policies, -> { order(active: :desc, position: :asc, id: :asc) }
    imc_populate_api_name

    alias_attribute :title, :name
    central_publishable central_target: :assignment_policy, blueprint: PolicyBlueprint
    before_save :set_audit_fields

    publish_instance_config

    def add_position
      self.position = self.class.where(account_id: account_id, workspace_id: workspace_id).maximum(:position).to_i + 1
    end

    def condition_data
      data.with_indifferent_access['conditions'] || {}
    end

    def load_weight
      data.with_indifferent_access['assignment_config']['load_score'] / 100.0
    end

    def skill_weight
      return 0.0 unless Account.current.agent_skills_configured? && FreddyConfigs.agent_skill_routing_enabled?
      data.with_indifferent_access['assignment_config']['skill_score'] / 100.0
    end

    def imc_configuration_name
      "#{module_type.capitalize}AssignmentPolicyConfiguration"
    end

    def imc_api_name_base_column
      name
    end

    def assign_to_all_agents?
      availability.eql?(false)
    end

    def assign_to_available_agents?
      availability.eql?(true)
    end

    def set_audit_fields
      uid = User.current&.id
      self.created_by ||= uid if new_record?
      self.updated_by = uid
    end

    def availability
      data.with_indifferent_access['assignment_config']['availability']
    end

    def collect_model_changes_v2
      super()
      @central_changes[:position] = frontend_positions if @central_changes.key?(:position) && frontend_positions.present? # position from ui perspective
    end

    def max_rules
      assignment_policy_count = Workspace.current ? Workspace.current.assignment_policies.count : Account.current.assignment_policies.count
      errors.add(:base, I18n.t('activerecord.errors.models.assignment_policy.max_limit_reached',  module_type: I18n.t("modules.#{module_type}") )) if assignment_policy_count >= IntelligentAssignment::Public::Constants::MAX_POLICIES
    end
  end
end
