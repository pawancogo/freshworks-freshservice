# frozen_string_literal: true
def self.account
  Account.current
end

def self.current_user
  User.current
end

return if account.purchase_orders.exists?

vendor = Itil::Vendor.seed(:account_id, :name) do |v|
  v.account_id = account.id
  v.name = 'Dell'
  v.description = ''
end

Address.seed(:account_id, :addressable_id) do |a|
  a.first_name = ''
  a.last_name = ''
  a.address1 = '1 Infinite Loop'
  a.address2 = ''
  a.country = 'United States'
  a.state = 'Texas'
  a.city = 'Round Rock'
  a.zip = '78664'
  a.account_id = account.id
  a.addressable_id = vendor.id
  a.addressable_type = 'Itil::Vendor'
end

vendor.reload

line_items = [{
                name: 'Dell Laptops',
                item_type_id: 3,
                item_id: nil,
                description: 'Laptops W/ 10th Gen Intel Core Processor',
                cost: 1000,
                ordered: 10,
                tax: 12.5,
              },
              {
                name: 'Laptop sleeves',
                item_type_id: 3,
                item_id: nil,
                description: '13" black laptop sleeves',
                cost: 15,
                ordered: 10,
                tax: 0,
              },
]

custom_fields_data = {cf_terms_and_conditions: '1. Please quote the Purchase Order (P.O.) number on your bills and on any other correspondence in connection with this order.
  2. The company does not accept any responsibility for any order unless it is issued on company\'s official P.O. duly signed by authorised signatory. However no physical signature is required in case of electronic copy generated through system.
  3. Please confirm acceptance of this order to company\'s materials department. In the absence of such acceptance, the delivery of any material, equipment or services shall constitute full acceptance by the Supplier of the terms and conditions herein.
  4. Payment will be made after 60 days from the date of receipt of supplies unless otherwise specified.'}

if current_user && vendor && vendor.address && account.purchase_order_form
  Pom::PurchaseOrder.seed_once(:account_id) do |po|
    po.user_id = current_user&.id
    po.account_id = account.id
    po.po_number = 'PO-1'
    po.name = 'Purchase Order for Dell laptops'
    po.vendor_id = vendor.id
    po.vendor_details = "#{vendor.address.address1}\n#{vendor.address.city}\n#{vendor.address.state}\n#{vendor.address.country}\n#{vendor.address.zip}".strip
    po.expected_delivery_date = (Time.current + 2.days).strftime('%F').to_s
    po.shipping_address = 'Level 28, 161 Castlereagh Street, Sydney NSW 2000'
    po.billing_same_as_shipping = true
    po.billing_address = 'Level 28, 161 Castlereagh Street, Sydney NSW 2000'
    po.currency_code = 'USD'
    po.conversion_rate = 1
    po.status_id = 20
    po.items_attributes = line_items
    po.discount_percentage = 5
    po.tax_percentage = 0
    po.shipping_cost = 200
    po.custom_field = custom_fields_data
    po.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
  end
end
