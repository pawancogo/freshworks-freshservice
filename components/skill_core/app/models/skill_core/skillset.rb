# frozen_string_literal: true

module SkillCore
  class Skillset < ApplicationRecord
    self.table_name = :skillsets
    self.primary_key = :id

    belongs_to_account
    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :skillsets
    belongs_to :parent, class_name: 'SkillCore::Skillset', optional: true

    enum status: ::SkillCore::Skillsets::Constants::STATUS
    enum state: ::SkillCore::Skillsets::Constants::STATE

    validates :name, :description, :account_id, :workspace_id, presence: true
    handle_record_not_unique(index: 'index_skillsets_on_acc_id_name_status', message: { name: :taken })

    before_create :add_position, unless: :draft_from_published?

    scope :latest, -> { where(is_latest_version: true) }
    scope :non_deleted, -> { where.not(state: SkillCore::Skillsets::Constants::STATE[:deleted]) }
    scope :published, -> { non_deleted.where(status: SkillCore::Skillsets::Constants::STATUS[:published]) }
    scope :draft, -> { where(status: SkillCore::Skillsets::Constants::STATUS[:draft]) }
    scope :archived, -> { where(state: SkillCore::Skillsets::Constants::STATE[:archived]) }
    scope :deleted, -> { where(state: SkillCore::Skillsets::Constants::STATE[:deleted]) }
    scope :active, -> { where(state: SkillCore::Skillsets::Constants::STATE[:active]) }
    scope :non_default, -> { where(default: false) }
    scope :default, -> { where(default: true) }

    scope :search_by_name, ->(query) do
      next all if query.blank?

      where('name LIKE ?', "%#{sanitize_sql_like(query.strip)}%")
    end

    scope :exclude_published_deleted, -> {
      where.not(
        state: ::SkillCore::Skillsets::Constants::STATE[:deleted],
        status: ::SkillCore::Skillsets::Constants::STATUS[:published]
      )
    }

    scope :conflicting_meta, ->(keywords: [], sample_ticket_ids: []) do
      return none if keywords.blank? && sample_ticket_ids.blank?

      conditions, values = [], []

      if keywords.present?
        conditions << "JSON_OVERLAPS(meta->'$.keywords', ?)"
        values << keywords.to_json
      end

      if sample_ticket_ids.present?
        conditions << "JSON_OVERLAPS(meta->'$.sample_ticket_ids', ?)"
        values << sample_ticket_ids.to_json
      end

      where(conditions.join(' OR '), *values)
    end

    def meta
      (super || {}).with_indifferent_access
    end

    def display_name
      name.delete_suffix("__#{account_id}_#{workspace_id}")
    end

    private

    def draft_from_published?
      parent_id.present?
    end

    def add_position
      max = self.class.where(account_id: account_id, workspace_id: workspace_id).maximum(:position)
      self.position = max.to_i + 1
    end
  end
end
