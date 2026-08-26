# frozen_string_literal: true

module Policy
  module Concerns
    module BasePolicy
      extend ActiveSupport::Concern

      included do
        include Workspace::ModelMethods
        include ::InstanceManagementConcerns::ApiNameGenerator

        self.table_name = :policies
        self.primary_key = :id

        belongs_to_account
        belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
        belongs_to :created_by_user, class_name: '::User', foreign_key: :created_by, optional: true
        belongs_to :updated_by_user, class_name: '::User', foreign_key: :updated_by, optional: true
        belongs_to :published_policy, class_name: name, optional: true
        has_one :draft_policy, class_name: name, foreign_key: :published_policy_id, dependent: :nullify
        has_one :policy_detail, class_name: 'Policy::PolicyDetail', foreign_key: :policy_id, dependent: :destroy, autosave: true

        # Enums for module_type, policy_type, and status
        enum module_type: ::Policy::Constants::MODULE_TYPE
        enum policy_type: ::Policy::Constants::POLICY_TYPE
        enum status: ::Policy::Constants::STATUS

        # Validations
        validates :name, presence: true
        validates :module_type, presence: true
        validates :policy_type, presence: true
        validates :position, presence: true, if: :active?

        # Scopes
        scope :active, -> { where(active: true, deleted: false) }
        scope :inactive, -> { where(active: false, deleted: false) }
        scope :not_deleted, -> { where(deleted: false) }
        scope :standalone, -> { where(published_policy_id: nil) }
        scope :search_by_name, ->(query) { where(arel_table[:name].matches("%#{sanitize_sql_like(query)}%")) if query.present? }
        scope :by_module_type, ->(module_type) { where(module_type: module_type) if module_type }
        scope :by_policy_type, ->(policy_type) { where(policy_type: policy_type) if policy_type }
        scope :by_module_and_policy_type, ->(module_type, policy_type) do
          where(module_type: module_type, policy_type: policy_type) if module_type && policy_type
        end
        default_scope { order(Arel.sql('position IS NULL, position ASC')) }

        before_validation :enforce_draft_constraints, if: :draft?
        before_validation :set_default_position, on: :create, if: -> { position.nil? && !draft? }
        before_create :ensure_policy_detail

        alias_attribute :title, :name

        handle_record_not_unique(index: 'index_policies_on_acc_ws_mod_pol_status_name', message: { name: :taken })
      end

      def condition_data
        policy_detail&.condition_data || {}
      end

      def action_data
        policy_detail&.action_data || {}
      end

      def condition_data=(value)
        ensure_policy_detail
        policy_detail.condition_data = value
      end

      def action_data=(value)
        ensure_policy_detail
        policy_detail.action_data = value
      end

      def active?
        active && !deleted
      end

      def soft_delete!
        update(deleted: true, active: false)
      end

      private

      def enforce_draft_constraints
        self.active = false
        self.position = nil
      end

      def ensure_policy_detail
        build_policy_detail(account_id: account_id) if policy_detail.blank?
      end

      def set_default_position
        max_position = self.class.where(
          account_id: account_id,
          workspace_id: workspace_id,
          module_type: module_type,
          policy_type: policy_type
        ).maximum(:position).to_i
        self.position = max_position + 1
      end
    end
  end
end
