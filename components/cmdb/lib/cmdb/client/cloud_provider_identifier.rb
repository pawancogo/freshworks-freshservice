# frozen_string_literal: true
class Cmdb::Client::CloudProviderIdentifier
  def initialize(args)
    args = HashWithIndifferentAccess.new(args)
    @item_data = args[:item_data]
    @serial_number = ( args[:serial_number]&.downcase || '')
  end

  def provider
    return @item_data.dig('CloudInfo', 'provider') if @item_data.dig('CloudInfo', 'provider').present?
    return 'VMWARE_VCENTER' if vmware?
    nil
  end

  def vmware?
    manufacturer = @item_data['Device']['manufacturer']&.strip&.downcase || ''
    model = @item_data['Device']['model']&.strip&.downcase || ''
    (manufacturer.start_with?('vmware') || model.start_with?('vmware') || @serial_number.start_with?('vmware'))
  end

  def virtual_machine?
    model = @item_data['Device']['model']&.strip&.downcase || ''
    model.include?('virtual')
  end
end
