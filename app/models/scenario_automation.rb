class ScenarioAutomation < VaRule

  include Search::ElasticSearchIndex
  include Helpdesk::Accessible::ElasticSearchMethods
  include ::SearchConcerns::EsIndex
  include ::UtilityConcerns::CentralService
  belongs_to_account
  
  default_scope { where(rule_type: Va::Config::SCENARIO_AUTOMATION) }

  has_one :accessible, class_name: 'Helpdesk::Access', as: 'accessible', dependent: :destroy

  accepts_nested_attributes_for :accessible
  
  alias_attribute :helpdesk_accessible, :accessible 

  delegate :groups, :users, :visible_to_me?,:visible_to_only_me?, to: :accessible

  before_validation :validate_name
  before_save :set_active

  scope :shared_scenarios, lambda { |user|
    joins("JOIN helpdesk_accesses acc ON
      acc.accessible_id = va_rules.id AND
      acc.accessible_type = 'VARule' AND
      va_rules.account_id=#{user.account_id} AND
      acc.account_id = va_rules.account_id")
    .where("acc.access_type != #{Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]}")
    .order(:name)
  }

  scope :only_me, lambda { |user|
    joins("JOIN helpdesk_accesses acc ON
      acc.accessible_id = va_rules.id AND
      acc.accessible_type = 'VARule' AND
      va_rules.account_id=#{user.account_id} AND
      acc.account_id = va_rules.account_id
      inner join user_accesses ON acc.id= user_accesses.access_id AND
      acc.account_id= user_accesses.account_id")
    .where("acc.access_type=#{Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]} AND 
      user_accesses.user_id=#{user.id} ")
    .order(:name)
  }

  central_publishable central_target: :scenario_automation, blueprint: ScenarioAutomationBlueprint

  INCLUDE_ASSOCIATIONS_BY_CLASS = {
    ScenarioAutomation => {include: [{accessible: [:group_accesses, :user_accesses]}]}
  }

  def to_esv2_json
    only_parameters = [:account_id, :name, :rule_type, :active]
    only_parameters << :workspace_id
    as_json(root: false,
            tailored_json: true,
            methods: [:es_access_type, :es_group_accesses, :es_user_accesses],
            only: only_parameters
            ).to_json
  end

  private

  def validate_name
    if !self.accessible.user_access_type? && (self.name_changed? || access_type_changed?)
      scen_ids = Workspace.current.scn_automations.shared_scenarios(User.current).where("va_rules.name = ?", name).ids
      scen_ids = scen_ids.select{|id| id != self.id} if !self.new_record?
      unless scen_ids.empty?
        self.errors.add(:base,I18n.t('automations.duplicate_title'))
        throw(:abort)
      end
    end
    true
  end

  def access_type_changed?
    if (!self.new_record? and self.accessible.access_type_changed?)
      return (self.accessible.changes.fetch("access_type")[0]==Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users])
    end
    false
  end

  def check_model_changes?
    true
  end
  def push_to_central_v2?
    return false if central_v2_operation.eql?(:update) && (@central_changes.empty? || @central_changes.except(:updated_at).empty?)
    true
  end

  def set_active
    self.active = true
  end

end
