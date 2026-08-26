class Itil::Domain < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern

  self.table_name = "itil_domains"

  #This model is common for both AD User Domains and Department Domains scenarios. Ensure that any changes made in this model, tested in both impact areas.
  belongs_to_account
  has_many :ad_users, class_name: "Itil::AdUser"
  belongs_to :department, class_name: "Itil::Department", foreign_key: "department_id"

  xss_sanitize  only: [:name], plain_sanitizer: [:name]
  
  validates_presence_of :name, :domain_source
  handle_record_not_unique(index: "index_itil_domains_on_account_id_domain_source_name", message: { name: :taken })

  scope :adsync_domains, -> { where(domain_source: DOMAIN_SOURCE[:adsync]) }
  scope :department_domains, -> { where(domain_source: DOMAIN_SOURCE[:department]) }

  before_save :downcase_and_strip, if: :department_source?
  handle_sandbox_operation

  DOMAIN_SOURCE = {
    adsync: 1,
    department: 2
  }

  private

  def downcase_and_strip
    self.name.downcase!
    self.name.strip!
  end

  def department_source?
    domain_source == DOMAIN_SOURCE[:department]
  end

  def ad_source?
    domain_source == DOMAIN_SOURCE[:adsync]
  end

end