# frozen_string_literal: true

# rubocop:disable Metrics/AbcSize
class Pom::FormservFieldsDelete < BaseWorker
  sidekiq_options queue: :random_jobs, failures: :exhausted

  def perform(args)
    args.symbolize_keys!
    if args[:mod].eql?('purchase_order') # handled for blob columns
      account = Account.current
      form = account.send(:purchase_order_form)
      if args[:column_name].starts_with?('cf_blob')
        Pom::PurchaseOrderTextFieldData.where(account_id: account.id).includes(:purchase_order).find_each(batch_size: 500) do |form|
          next unless (form[:blob] && form[:blob][args[:column_name]]).present?
          form[:blob].delete(args[:column_name])
          form.update(blob: form[:blob])
          form.purchase_order.send(:push_to_central_v2)
        end
      else
        options = { exec_method_name: { push_to_central_v2: nil }, exec_method_relation: 'purchase_order',
                    exec_method_class: Pom::PurchaseOrder, select: [ "#{Pom::PurchaseOrderFieldData.table_name}.id", 'purchase_order_id' ]}
        Pom::PurchaseOrderFieldData.where(account_id: account.id).update_all_in_batches("#{args[:column_name]}=null", "#{args[:column_name]} IS NOT NULL", options)
      end
    end
    form.delete_field(args[:field_id])
  end
end
# rubocop:enable Metrics/AbcSize
