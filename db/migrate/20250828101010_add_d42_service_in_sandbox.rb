class AddD42ServiceInSandbox < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    service = InstanceService.find_or_create_by(
      name: 'Device42',
      host_url: 'arvi-d42-test9.freshtitans.com/itam/instance_management/sdk',
      is_remote: true
    )
    service.save!
  end

  def self.down
    service = InstanceService.find_by(name: 'Device42')
    service.instance_service_modules.destroy_all
    service.destroy!
  end
end
