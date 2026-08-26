# frozen_string_literal: true
class CreateDiscoveryConfigurations < ActiveRecord::Migration[5.2]
  shard :none

  MODEL_IDENTIFIERS = {
    'MacBookPro10,2' => 'Apple MacBook Pro 13',
    'MacBookPro9,2' => 'Apple MacBook Pro (13-inch, 2012)',
    'MacBookPro8,1' => 'Apple MacBook Pro (13-inch, 2011)',
    'MacBookPro7,1' => 'Apple MacBook Pro (13-inch, 2010)',
    'MacBookPro5,5' => 'Apple MacBook Pro (13-inch, 2009)',
    'MacBookPro11,1' => 'Apple MacBook Pro 13',
    'MacBookPro13,1' => 'Apple MacBook Pro (13-inch, 2016)',
    'MacBookPro13,2' => 'Apple MacBook Pro (13-inch, 2016)',
    'MacBookPro14,1' => 'Apple MacBook Pro (13-inch, 2017)',
    'MacBookPro14,2' => 'Apple MacBook Pro (13-inch, 2017)',
    'MacBookPro15,2' => 'Apple MacBook Pro 13',
    'MacBookPro15,4' => 'Apple MacBook Pro (13-inch, 2019',
    'MacBookPro12,1' => 'Apple MacBook Pro (13-inch, 2015)',
    'MacBookPro10,1' => 'Apple MacBook Pro 15',
    'MacBookPro9,1' => 'Apple MacBook Pro (15-inch, 2012)',
    'MacBookPro8,2' => 'Apple MacBook Pro (15-inch, 2011)',
    'MacBookPro6,2' => 'Apple MacBook Pro (15-inch, 2010)',
    'MacBookPro5,3' => 'Apple MacBook Pro (15-inch, 2009)',
    'MacBookPro5,1' => 'Apple MacBook Pro (15-inch, 2008)',
    'MacBookPro3,1' => 'Apple MacBook Pro 15',
    'MacBookPro2,2' => 'Apple MacBook Pro 15',
    'MacBookPro1,1' => 'Apple MacBook Pro 15',
    'MacBookPro11,2' => 'Apple MacBook Pro 15',
    'MacBookPro11,3' => 'Apple MacBook Pro 15',
    'MacBookPro11,4' => 'Apple MacBook Pro (15-inch, 2015)',
    'MacBookPro11,5' => 'Apple MacBook Pro (15-inch, 2015)',
    'MacBookPro13,3' => 'Apple MacBook Pro (15-inch, 2016)',
    'MacBookPro14,3' => 'Apple MacBook Pro (15-inch, 2017)',
    'MacBookPro15,1' => 'Apple MacBook Pro 15',
    'MacBookPro15,3' => 'Apple MacBook Pro (15-inch, 2019)',
    'MacBookPro8,3' => 'Apple MacBook Pro (17-inch, 2011)',
    'MacBookPro6,1' => 'Apple MacBook Pro (17-inch, 2010)',
    'MacBookPro5,2' => 'Apple MacBook Pro (17-inch, 2009)',
    'MacBookPro4,1' => 'Apple MacBook Pro 17',
    'MacBookPro2,1' => 'Apple MacBook Pro 17',
    'MacBookPro1,2' => 'Apple MacBook Pro 17',
    'MacBookPro16,1' => 'Apple MacBook Pro (16-inch, 2019)',
    'MacBookPro16,4' => 'Apple MacBook Pro (16-inch, 2019)',
    'MacBookPro16,2' => 'Apple MacBook Pro (13-inch, 2020)',
    'MacBookPro16,3' => 'Apple MacBook Pro (13-inch, 2020)',
    'MacBookPro17,1' => 'Apple MacBook Pro (13-inch, 2020)',
    'MacBookPro18,1' => 'Apple MacBook Pro (16-inch, 2021)',
    'MacBookPro18,2' => 'Apple MacBook Pro (16-inch, 2021)',
    'MacBookPro18,3' => 'Apple MacBook Pro (14-inch, 2021)',
    'MacBookPro18,4' => 'Apple MacBook Pro (14-inch, 2021)',
    'Mac14,7' => 'Apple MacBook Pro (13-inch, 2022)',
    'Mac14,6' => 'Apple MacBook Pro (16-inch, 2023)',
    'Mac14,10' => 'Apple MacBook Pro (16-inch, 2023)',
    'Mac14,5' => 'Apple MacBook Pro (14-inch, 2023)',
    'Mac14,9' => 'Apple MacBook Pro (14-inch, 2023)',
    'Mac15,7' => 'Apple MacBook Pro (16-inch, 2023)',
    'Mac15,9' => 'Apple MacBook Pro (16-inch, 2023)',
    'Mac15,11' => 'Apple MacBook Pro (16-inch, 2023)',
    'Mac15,6' => 'Apple MacBook Pro (14-inch, 2023)',
    'Mac15,8' => 'Apple MacBook Pro (14-inch, 2023)',
    'Mac15,10' => 'Apple MacBook Pro (14-inch, 2023)',
    'Mac15,3' => 'Apple MacBook Pro (14-inch, 2023)',
    'Mac16,7' => 'Apple MacBook Pro (16-inch, 2024)',
    'Mac16,5' => 'Apple MacBook Pro (16-inch, 2024)',
    'Mac16,6' => 'Apple MacBook Pro (14-inch, 2024)',
    'Mac16,8' => 'Apple MacBook Pro (14-inch, 2024)',
    'Mac16,1' => 'Apple MacBook Pro (14-inch, 2024)',
    'Mac14,15' => 'Apple MacBook Air 14',
    'Mac14,2' => 'Apple MacBook Air M2',
    'Mac10,1' => 'Apple MacBook Air M1',
    'Mac9,1' => 'Apple MacBook Air 13'
  }

  def self.up
    create_table_sql = "CREATE TABLE `discovery_configurations` (
    `id` BIGINT(20) UNSIGNED NOT NULL PRIMARY KEY AUTO_INCREMENT,
    `key` VARCHAR(255) COLLATE utf8_unicode_ci NOT NULL,
    `value` VARCHAR(255) COLLATE utf8_unicode_ci NOT NULL,
    `entry_type` INT(11) NOT NULL,
    UNIQUE KEY `index_discovery_configuration_on_key_and_entry_type` (`key`, `entry_type`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"

    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'discovery_configurations',
      shards: 'global'
    })

    MODEL_IDENTIFIERS.each do |key, value|
      insert_sql = "INSERT INTO discovery_configurations (`key`, `value`, `entry_type`) VALUES ('#{key}', '#{value}', 1)"
      ActiveRecord::Base.connection.execute(insert_sql)
    end
  end

  def self.down
    drop_table :discovery_configurations
  end
end
