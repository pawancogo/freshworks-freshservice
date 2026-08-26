# frozen_string_literal: true
class Journey < ApplicationRecord
  include Tableless
  include ::UtilityConcerns::CentralService
  include JourneyModelMethods

  attr_accessor :privileges, :journey_type

  attribute :id, :big_integer
  attribute :account_id, :big_integer
  attribute :title, :string
  attribute :group_id, :big_integer
  attribute :owner_id, :big_integer
  attribute :requester_id, :big_integer
  attribute :requested_for_id, :big_integer
  attribute :status, :string
  attribute :workspace_id, :integer
  attribute :display_id, :big_integer
  attribute :human_display_id, :string
  attribute :created_at, :datetime
  attribute :assigned_activities, :big_integer
  has_many :itil_tasks, as: :taskable, class_name: 'Itil::ItTask', dependent: :destroy
  belongs_to :owner, class_name: 'User'
  belongs_to :requester, class_name: 'User'
  belongs_to :requested_for, class_name: 'User'
  belongs_to :group, class_name: 'Group'
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  attribute :journey_config_id, :big_integer
  attribute :journey_id, :big_integer
  attribute :version, :integer
  attribute :journey_type_id, :integer
  attribute :updated_at, :datetime
  attribute :additional_info, :json

  belongs_to_account
  # formserv: true is included to avoid after commit callbacks for journey model for central concern
  central_publishable formserv: true, central_target: :journey, blueprint: Journey::JourneyBlueprint

  def self.build(ids = nil)
    ids = Array(ids)
    Journeys::JourneyService.new.journey_request_objects_response(ids)
  end

  def self.build_by_display_id(ids = nil)
    ids = Array(ids)
    Journeys::JourneyService.new.journey_request_objects_response(ids, fetch_by_display_id: true)
  end

  def closed?
    # TODO: to check with journey api and get the status if needed
    false
  end

  def to_liquid
    @journey_drop ||= ::Journeys::JourneyDrop.new self
  end

  def subject
    title || 'Journey Request'
  end

  def reply_email_config
    primary_config = Account.current.primary_email_config
    return primary_config unless Account.current.multiple_portals_itsm_enabled?

    workspace.primary_email_config.presence || primary_config
  end
end
