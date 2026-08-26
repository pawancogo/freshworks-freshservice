# frozen_string_literal: true

# `Entity::Entity` is the model for the `entities` table.
# It is used to store entity (Multi-Entity Mode) details.
# This model captures the entity details for the account.
module Entity
  class Entity < ApplicationRecord
    include Cache::Memcache::Entity
    include RedisDisplayId::Enabler
    include Constants

    self.table_name = 'entities'
    self.primary_key = :id

    attr_accessor :new_helpdesk_permissible_domains, :removed_helpdesk_permissible_domains

    belongs_to_account
    serialize :metadata, Hash

    enable_redis_display_id(
      key_proc: proc {
        "#{$redis_namespace}:#{Redis::RedisKeys.key(:entity_display_id, Account.current.id)}"
      },
      column: :display_id
    )

    enum status: STATUSES

    validates :name, :status, :created_by, presence: true
    validates :description, length: { maximum: 2000 }, allow_nil: true
    validates :name, uniqueness: { scope: :account_id }
    validates :display_id, uniqueness: { scope: :account_id }

    scope :visible, -> { where('display_id != ? and status != ?', GLOBAL_ENTITY_DISPLAY_ID, statuses[:deleted]) }

    after_commit :clear_cache
    after_commit :multi_entity_migration, on: :create, unless: -> { global_entity? || primary_entity? }

    has_many :workspace_entities,
             class_name: 'Entity::WorkspaceEntity',
             primary_key: :display_id,
             inverse_of: :entity,
             dependent: :destroy
    has_many :workspaces,
             class_name: '::Workspace',
             through: :workspace_entities,
             source: :workspace
    belongs_to :creator, class_name: 'User', foreign_key: :created_by, inverse_of: false
    has_one :entity_logo, -> { where(description: %w[entity_logo]) }, as: :attachable, class_name: 'Helpdesk::Attachment', dependent: :destroy, inverse_of: :attachable
    has_many :helpdesk_permissible_domains,
             primary_key: :display_id,
             dependent: :destroy,
             inverse_of: :entity

    accepts_nested_attributes_for :entity_logo
    accepts_nested_attributes_for :helpdesk_permissible_domains, allow_destroy: true

    def subscribed_workspace_ids
      workspace_entities.pluck(:workspace_id)
    end

    def email_domains
      helpdesk_permissible_domains_from_cache
    end

    def email_domains=(list)
      t_helpdesk_permissible_domains_attributes = CustomNestedAttributes.new(list, self).helpdesk_permissible_domains_attributes if list.present? || email_domains.present?
      return if t_helpdesk_permissible_domains_attributes.nil?

      self.new_helpdesk_permissible_domains = t_helpdesk_permissible_domains_attributes.reject { |item| item[:_destroy] }.map { |item| item[:domain] }
      self.removed_helpdesk_permissible_domains = t_helpdesk_permissible_domains_attributes.filter_map do |item|
        item[:domain] if item[:_destroy] == true
      end
      self.helpdesk_permissible_domains_attributes = t_helpdesk_permissible_domains_attributes
      clear_helpdesk_permissible_domains_from_cache
    end

    def logo_id
      metadata.dig(:logo_id) || DEFAULT_LOGO_ID
    end

    def logo_icon
      metadata.dig(:logo_icon)
    end

    def timezone
      metadata.dig(:timezone)
    end

    def language
      metadata.dig(:language)
    end

    def global_entity?
      display_id == GLOBAL_ENTITY_DISPLAY_ID
    end

    def primary_entity?
      primary?
    end

    class << self
      def global_entity
        Account.current.global_entity_from_cache
      end

      def primary_entity
        Account.current.entities_from_cache.find(&:primary?)
      end
    end

    private

    # Callbacks
    def multi_entity_migration
      return unless Account.current.entities_from_cache.length == MULTI_ENTITY_LENGTH

      account.update_account_additional_settings_entity_mode(false)
    end

    # Helpers
    def more_than_one_entity?
      account.more_than_one_entity?
    end

    def clear_cache
      account.clear_entities_from_cache
      account.clear_entity_logo_from_cache
      clear_entity_logo_url_cache
    end
  end
end
