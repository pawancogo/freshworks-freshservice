# frozen_string_literal: true
module Asset::AzureDiscoverySpecHelper
  def get_azure_key_vault_payload
    azure_key_vault = make_key_vault_payload('AZURE')
    azure_key_vault[:metadata][:sub_category] = 'AZURE'
    azure_key_vault[:payload].each do |each_payload|
      each_payload.push(make_azure_key_vault_payload)
    end
    azure_key_vault
  end

  def make_key_vault_payload(provider)
    key_vault_payload = {}
    key_vault_payload[:metadata] = common_metadata
    key_vault_payload[:metadata][:action] = 'UPSERT_KEY_VAULT'
    key_vault_payload[:metadata][:payload_type] = 'KEY_VAULT'
    payload = []
    5.times do
      current_key_vault = []
      key_vault_props = { type: 'KEY_VAULT' }
      props = {}
      props[:item_id] = SecureRandom.uuid
      props[:item_name] = Faker::Name.name
      key_vault_props[:data] = props
      current_key_vault.push(key_vault_props)
      current_key_vault.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      payload.push(current_key_vault)
    end
    key_vault_payload[:payload] = payload
    key_vault_payload
  end

  def make_azure_key_vault_payload
    azure_props = { type: 'AZURE' }
    props = {}
    props[:resource_type] = Faker::Lorem.characters(number: 30)
    azure_props[:data] = props
    azure_props
  end

  def get_azure_subscription_payload
    azure_subscription = make_subscription_payload('AZURE')
    azure_subscription[:metadata][:sub_category] = 'AZURE'
    azure_subscription[:payload].each do |each_payload|
      each_payload.push(make_azure_subscription_payload)
    end
    azure_subscription
  end

  def make_subscription_payload(provider)
    subscription_payload = {}
    subscription_payload[:metadata] = common_metadata
    subscription_payload[:metadata][:action] = 'UPSERT_SUBSCRIPTION'
    subscription_payload[:metadata][:payload_type] = 'SUBSCRIPTION'
    payload = []
    5.times do
      current_subscription = []
      subscription_props = { type: 'SUBSCRIPTION' }
      props = {}
      props[:item_id] = SecureRandom.uuid
      props[:item_name] = Faker::Name.name
      subscription_props[:data] = props
      current_subscription.push(subscription_props)
      current_subscription.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      payload.push(current_subscription)
    end
    subscription_payload[:payload] = payload
    subscription_payload
  end

  def make_azure_subscription_payload
    azure_props = { type: 'AZURE' }
    props = {}
    props[:authorization_source] = Faker::Lorem.characters(number: 30)
    props[:tenant_id] = Faker::Lorem.characters(number: 30)
    props[:subscription_state] = Asset::CloudDiscoveryDataConstants::SUBSCRIPTION_STATE_LIST.sample
    props[:location_placement_id] = Faker::Lorem.characters(number: 30)
    props[:quota_id] = Faker::Lorem.characters(number: 30)
    props[:spending_limit] = Faker::Lorem.characters(number: 30)
    props[:resource_type] = Faker::Lorem.characters(number: 30)
    azure_props[:data] = props
    azure_props
  end

  def get_azure_resource_group_payload
    azure_resource_group = make_resource_group_payload('AZURE')
    azure_resource_group[:metadata][:sub_category] = 'AZURE'
    azure_resource_group[:payload].each do |each_payload|
      each_payload.push(make_azure_resource_group_payload)
    end
    azure_resource_group
  end

  def make_resource_group_payload(provider)
    resource_group_payload = {}
    resource_group_payload[:metadata] = common_metadata
    resource_group_payload[:metadata][:action] = 'UPSERT_RESOURCE_GROUP'
    resource_group_payload[:metadata][:payload_type] = 'RESOURCE_GROUP'
    payload = []
    5.times do
      current_resource_group = []
      resource_group_props = { type: 'RESOURCE_GROUP' }
      props = {}
      props[:item_id] = SecureRandom.uuid
      props[:item_name] = Faker::Name.name
      resource_group_props[:data] = props
      current_resource_group.push(resource_group_props)
      current_resource_group.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      payload.push(current_resource_group)
    end
    resource_group_payload[:payload] = payload
    resource_group_payload
  end

  def make_azure_resource_group_payload
    azure_props = { type: 'AZURE' }
    props = {}
    props[:resource_type] = Faker::Lorem.characters(number: 30)
    props[:provisioning_state] = Faker::Lorem.characters(number: 30)
    azure_props[:data] = props
    azure_props
  end

  def get_azure_application_gateway_payload
    azure_application_gateway = make_application_gateway_payload('AZURE')
    azure_application_gateway[:metadata][:sub_category] = 'AZURE'
    azure_application_gateway[:payload].each do |each_payload|
      each_payload.push(make_azure_application_gateway_payload)
    end
    azure_application_gateway
  end

  def make_application_gateway_payload(provider)
    application_gateway_payload = {}
    application_gateway_payload[:metadata] = common_metadata
    application_gateway_payload[:metadata][:action] = 'UPSERT_APPLICATION_GATEWAY'
    application_gateway_payload[:metadata][:payload_type] = 'APPLICATION_GATEWAY'
    payload = []
    5.times do
      current_application_gateway = []
      application_gateway_props = { type: 'APPLICATION_GATEWAY' }
      props = {}
      props[:item_id] = SecureRandom.uuid
      props[:item_name] = Faker::Name.name
      application_gateway_props[:data] = props
      current_application_gateway.push(application_gateway_props)
      current_application_gateway.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      payload.push(current_application_gateway)
    end
    application_gateway_payload[:payload] = payload
    application_gateway_payload
  end

  def make_azure_application_gateway_payload
    azure_props = { type: 'AZURE' }
    props = {}
    props[:resource_type] = Faker::Lorem.characters(number: 30)
    props[:ag_sku_name] = Asset::CloudDiscoveryDataConstants::AG_SKU_NAME_LIST.sample
    props[:ag_sku_tier] = Asset::CloudDiscoveryDataConstants::AG_SKU_TIER_LIST.sample
    props[:ag_provisioning_state] = Asset::CloudDiscoveryDataConstants::AG_PROVISIONING_STATE_LIST.sample
    props[:operational_state] = Asset::CloudDiscoveryDataConstants::OPERATIONAL_STATE_LIST.sample
    props[:resource_guid] = Faker::Lorem.characters(number: 30)
    props[:enable_http] = %w(true false).sample
    props[:minimum_capacity] = Random.rand(100)
    props[:maximum_capacity] = Random.rand(100)
    azure_props[:data] = props
    azure_props
  end
end
