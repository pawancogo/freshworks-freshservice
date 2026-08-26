class HelpdeskPermissibleDomain < ApplicationRecord


  belongs_to_account
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
  belongs_to :entity, class_name: 'Entity::Entity', primary_key: :display_id,
                          inverse_of: :helpdesk_permissible_domains

  validates_presence_of :domain
  validates :domain, uniqueness: { scope: :account_id }, unless: -> { account.multi_entity_ui? }

  before_validation :downcase_and_strip
  before_validation :validate_permissible_domain
  before_create :set_default_workspace_id
  before_create_for_account :set_default_entity_id, mode: :itsm

  private

  def downcase_and_strip
    self.domain = domain.downcase.strip if domain
  end

  def validate_permissible_domain
    url = UriParser.new(self.domain).valid_hosts
    if url[:errors]
      self.errors.add(:base, url[:errors])
    else
      self.domain = url[:hosts].first
    end
  end

  def set_default_workspace_id
    self.workspace_id ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def set_default_entity_id
    primary_entity = Entity::Entity.primary_entity
    return if primary_entity.nil?

    self.entity_id ||= primary_entity.display_id
  end
end

