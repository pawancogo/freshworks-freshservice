# frozen_string_literal: false

class UserFieldGroup < ApplicationRecord
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include ::UtilityConcerns::CentralService

  self.primary_key = :id

  enum visibility: {
    all_admins: 1,
    specific_admins: 2
  }

  FIELD_GROUPS_LIMIT = 20
  BASIC_INFORMATION_GROUP_NAME = 'fg_basic_information'
  ADDITIONAL_INFORMATION_GROUP_NAME = 'fg_additional_information'

  attr_accessor :role_scope_changes
  attr_accessor :skip_contact_fields_clear_cache
  alias_attribute :configuration_label, :label
  belongs_to_account
  belongs_to :contact_form, class_name: 'ContactForm', foreign_key: 'form_id', inverse_of: :user_field_groups
  has_many :contact_fields

  has_many :view_permissions, -> { where(privilege: PRIVILEGES[:view_field_groups]) }, as: :resource, class_name: 'DynamicRolePermission', inverse_of: :resource
  has_many :edit_permissions, -> { where(privilege: PRIVILEGES[:edit_field_groups]) }, as: :resource, class_name: 'DynamicRolePermission', inverse_of: :resource

  has_many :view_access_roles, class_name: 'Role', through: :view_permissions, dependent: :destroy, source: :role,
  after_add: ->(field_group, role) { field_group.collect_role_change(role, :view_access_roles, :add) },
  after_remove: ->(field_group, role) { field_group.collect_role_change(role, :view_access_roles, :remove) }

  has_many :edit_access_roles, class_name: 'Role', through: :edit_permissions, dependent: :destroy, source: :role,
  after_add: ->(field_group, role) { field_group.collect_role_change(role, :edit_access_roles, :add) },
  after_remove: ->(field_group, role) { field_group.collect_role_change(role, :edit_access_roles, :remove) }

  validates :label, uniqueness: { scope: [:account_id, :form_id], message: I18n.t('js_translations.user_field_group.validation.name_taken',  name: '%{value}') }, presence: true, length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :visibility, presence: true, numericality: { only_integer: true }
  validate :check_limit, on: :create

  before_create :set_defaults

  after_update_commit :touch_associated_user_fields, if: :visibility_previously_changed?
  after_commit :update_role_privilege
  after_commit :clear_contact_fields_cache, unless: :skip_contact_fields_clear_cache?
  after_commit :clear_cache
  before_destroy :delete_contact_fields

  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.label) }
  central_publishable central_target: :user_field_group, blueprint: UserFieldGroupBlueprint, on: %i[create update destroy]

  scope :public_user_field_groups, -> {
    where(visibility: UserFieldGroup.visibilities[:all_admins])
  }

  scope :permissible, ->(user) {
    privilege_scopes = user.workspace_privileges.map(&:privilege_scope).compact
    privileges = [PRIVILEGES[:edit_field_groups].to_s] | [PRIVILEGES[:view_field_groups].to_s]
    user_field_group_ids = privilege_scopes.flat_map { |scope| privileges.map { |privilege| scope[privilege] } }.flatten.compact.uniq if privilege_scopes.present?
    user_field_group_ids.present? ? public_user_field_groups.or(where(id: user_field_group_ids)) : public_user_field_groups
  }

  def set_defaults
    self[:name] = generate_name(self[:label]) if self[:name].to_s.empty?
    self[:default] ||= false
    self[:form_id] ||= Account.current.contact_form.id
  end

  def visibility
    visibility_before_type_cast
  end

  def config_module_type
    :UserFieldGroupConfiguration
  end

  def update_role_privilege
    SidekiqWorker.enqueue(UserFieldRoleUpdate, { role_scope_changes: @role_scope_changes })
  end

  def collect_properties_v2(options = {})
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params
  end

  def self.blueprint
    UserFieldGroupBlueprint
  end

  def collect_role_change(role, access, action)
    @role_scope_changes ||= {}
    @role_scope_changes[access] ||= {}
    @role_scope_changes[access][action] ||= []
    @role_scope_changes[access][action] << { id: role.id, name: role.name }
  end

  def collect_model_changes
    super
    @central_changes.merge!(@role_scope_changes) if @role_scope_changes.present?
  end

  private

  def generate_name(label)
    if label.ascii_only?
      "fg_#{label.strip.gsub(/\s/, '_').downcase}".squeeze('_')
    else
      param_label = label.parameterize('_').gsub('-', '_')
      "fg_#{param_label}_#{Zlib.crc32(label)}".squeeze('_')
    end
  end

  # This method is to touch all the associated user fields when field group is updated
  # Purpose : To push central payload for the associated user fields
  def touch_associated_user_fields
    contact_fields.find_each { |field| field.update(updated_at: Time.zone.now) }
  end

  def clear_cache
    Account.current.clear_user_field_groups_from_cache
  end

  def clear_contact_fields_cache
    contact_form.clear_contact_fields_cache
  end

  def delete_contact_fields
    contact_fields.each(&:delete_field)
  end

  def check_limit
    return unless Account.current.user_field_groups.count + 1 > FIELD_GROUPS_LIMIT
    errors.add(:base, I18n.t('js_translations.user_field_group.validation.max_limit',  limit: UserFieldGroup::FIELD_GROUPS_LIMIT ))
    throw(:abort)
  end

  def skip_contact_fields_clear_cache?
    !!skip_contact_fields_clear_cache
  end
end
