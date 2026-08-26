class Cmdb::RelationshipType < ApplicationRecord

  self.table_name = "cmdb_relationship_types"
  include Itil::SaveModelChanges
  include Itil::RestrictIfDefault
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include ::UtilityConcerns::CentralService

  belongs_to_account

  # Impact score can be added here in next phase.
  ADDITIONAL_INFO_ATTRIBUTES = [:upstream_impact, :downstream_impact]

  has_many :ci_relationships, :class_name => "Cmdb::CiRelationship", :foreign_key => :relationship_id

  validates_presence_of :forward_relationship, :backward_relationship

  validates_uniqueness_of :forward_relationship, scope: [:account_id, :backward_relationship], message: I18n.t('relationship.uniqueness_message'), case_sensitive: false

  after_commit :clear_cache

  central_publishable central_target: :relationship_type, blueprint: Cmdb::RelationshipTypeBlueprint

  before_destroy :check_if_relationship_used?
  xss_sanitize :only => [:forward_relationship,:backward_relationship,:description], :plain_sanitizer => [:forward_relationship,:backward_relationship,:description]
  populate_api_name api_name_generator: ->(instance) { instance.safe_send(:format_api_name) }

  def check_if_relationship_used?
    if ci_relationships.present?
    	errors.add :base, I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('cmdb.relationships.delete_issue'))
      throw(:abort)
    end
  end

  def as_json(options = {})
    options[:except]=[:description, :account_id, :is_default]
    super options.merge(:root => "relationship_type")
  end

  ADDITIONAL_INFO_ATTRIBUTES.each do |key|
    define_method(key) do
      additional_info[key]
    end

    define_method("#{key}=") do |value|
      data = additional_info
      data[key] = value.to_bool # revisit when we add additional json attributes.
      self.additional_info = data
    end
  end
  alias_method :impacts_upstream?, :upstream_impact
  alias_method :impacts_downstream?, :downstream_impact

  def additional_info
    value = self[:additional_info] || {}
    value.is_a?(String) ? JSON.parse(value, { symbolize_names: true }) : value.symbolize_keys
  end

  def additional_info=(value)
    self[:additional_info] = value&.to_json
  end

  def configuration_label
    "#{forward_relationship} <=> #{backward_relationship}"
  end

  def collect_properties_v2(options = {})
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params
  end

  def push_to_central_v2?
    @model_changes.present? || central_v2_operation.eql?(:destroy)
  end

  private

  def clear_cache
    Asset::Cache::RelationshipMap.clear_rel_types_cache if self.destroyed? || ([:forward_relationship, :backward_relationship] & model_changes.keys).any?
  end

  def config_module_type
    :RelationshipTypeConfiguration
  end

  def format_api_name
    [self.class.api_name_formator(trim_api_name(forward_relationship, length: 114)), self.class.api_name_formator(trim_api_name(backward_relationship, length: 114))].join(API_NAME_CONCATENATOR)
  end
end
