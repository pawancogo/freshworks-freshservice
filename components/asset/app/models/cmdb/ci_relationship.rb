class Cmdb::CiRelationship < ApplicationRecord
	include UseIndex

	include Rails.application.routes.url_helpers
  include Itil::SaveModelChanges
  include ::Itil::Activities
  include ::UtilityConcerns::CentralService
  include Asset::ActivityActorConcern

	self.table_name = "cmdb_ci_relationships"
  self.primary_key = :id

  attr_accessor :from_destroy_worker

  delegate :impacts_downstream?, :impacts_upstream?, to: :relationship

	belongs_to_account
	belongs_to :relationship, :class_name => "Cmdb::RelationshipType"
  belongs_to :primary, :polymorphic => true
  belongs_to :secondary, :polymorphic => true

	validates_uniqueness_of :primary_id, scope: [:account_id, :secondary_id, :secondary_type, :primary_type, :relationship_id], message: "Association already exists"
  validates_presence_of :primary_id, :secondary_id
  validates_presence_of :relationship, message: "type doesn't exist"
  default_scope { where(deleted: false) }

  central_publishable on: [:create, :destroy], central_target: :cmdb_relationship, blueprint: Asset::RelationshipBlueprint

  def central_v2_operation
    from_destroy_worker ? 'destroy' : super
  end

  # This method is overrided from CentralService.
  # Central destroy payload in worker is constructed using this method and destroy payload requires associations.
  def collect_properties_v2(options = {})
    params = super(options)
    if destroyed? || from_destroy_worker
      params.merge!(associations: blueprint.render_as_hash(self, view: :central_associations))
    end
    params
  end

	private

    def generate_activity_hash
      return {} unless(primary && secondary)
      activity_hash = {
        :initial => {
          :owner => User.current, :description => 'itil.activities.config_item.new_relationship_with_type.long', 
          :short_desc => 'itil.activities.config_item.new_relationship_with_type.short', :log_for => nil
        },
        :destroyed => { :owner => User.current, :description => 'itil.activities.config_item.relationship_deleted_with_type.long', 
          :short_desc => 'itil.activities.config_item.relationship_deleted_with_type.short', :log_for => nil
        }
      }

      if primary.class.name == "Cmdb::ConfigItem"
        constructed_data = construct_activity_data(primary)
        activity_hash[:initial].merge!( constructed_data ) 
        activity_hash[:destroyed].merge!( constructed_data ) 
      end

      if secondary.class.name == "Cmdb::ConfigItem"
        constructed_data = construct_activity_data(secondary, true)
        activity_hash[:initial][:self_log_hash] = constructed_data
        activity_hash[:destroyed][:self_log_hash] = constructed_data
      end

      activity_hash
    end

    def construct_activity_data(model, is_secondary = false)
      assoc_model = is_secondary ? primary : secondary
      {
        :log_for => model,
        :activity_data => { 
            :path => model.get_path, :title => model.to_s, 
            'relationship' => is_secondary ? relationship.backward_relationship : relationship.forward_relationship,
            'assoc_model_name' => assoc_model.to_s
          }.update(fetch_model_type assoc_model)
      }
    end

    def fetch_model_type model
      return {} if model.is_a? Cmdb::ConfigItem
      type = case model
          when Agent then
            "agent"
          when Cmdb::Application then
            'application'
          else #User,Dept  return the keys user/user_msp/department/department_msp
            is_msp = account.features_included?(:msp_plugin)
            key = model.class.name.demodulize.downcase
            is_msp ? "#{key}_msp" : key
        end
        {'assoc_model_type' => type} 
    end
end
