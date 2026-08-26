class Itil::ScanAgent < ApplicationRecord
  include Cmdb::Client::SerialNumberHandler
  self.table_name = "itil_scan_agents"
  self.primary_key = :id

  belongs_to_account
  belongs_to :probe, class_name: 'Itil::Probe'
  belongs_to :config_item, class_name: 'Cmdb::ConfigItem'
  has_many :scan_agent_data_trends, class_name: 'Itil::ScanAgentDataTrend', dependent: :destroy


  STATUS_CODES = {:uninstallation_triggered => 0, :uninstalled_successfully => 1 }
  OS_TYPES = {:windows => 1, :mac => 2, :linux => 3}
  AUTO_UPGRADE_STATUS = { disabled: 0, enabled: 1, errored: 2 }

  scope :permissible_through_config_items, -> (user, privilege = :view_ci) do
    permissible_asset_condition = Workspace::PermissibleQuery::Assets.build(user, :asset, privilege)
    joins('INNER JOIN cmdb_config_items on cmdb_config_items.id = itil_scan_agents.config_item_id and cmdb_config_items.account_id = itil_scan_agents.account_id')
    .where(permissible_asset_condition)
  end

  after_commit :update_es_index

  def serial_number=(value)
    self[:serial_number] = filter_serial_number(value)
  end

  def update_es_index
    asset_id = if self.config_item_id
      self.config_item_id
    elsif previous_changes[:config_item_id]
      previous_changes[:config_item_id][0]
    end
    update_es_doc(asset_id) if asset_id
  end

  def access_key
    JWT.encode({'id' => self.id}, access_key_secret)
  end

  def access_key_secret
    "#{self.created_at.to_fs(:db)}_#{self.account_id}"
  end

  def access_key_secret_temp
    "#{self.created_at}_#{self.account_id}"
  end

  private

  def update_es_doc(asset_id)
    ci = account.config_items.find_by(id: asset_id)
    Search::V2::Utils.enqueue_by_id(ci.id, account_id, 'Cmdb::ConfigItem', nil, event_uuid) if ci
  end
  
end
