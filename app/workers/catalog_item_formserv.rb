class CatalogItemFormserv < BaseWorker
  sidekiq_options queue: :catalog_item_form, failures: :exhausted, retry: 10

  include Catalog::FormservMethods
  include Catalog::V1Methods

  def perform(args)
    Rails.logger.info "CatalogItemFormserv perform start, args-#{args.to_json}"
    if args[:item_id]
      item = Account.current.catalog_items.find_by(id: args[:item_id])
      return unless item
      if args[:to_db]
        sync_form_to_db(item)
      else
        raise "Formserv update for item_id #{item.id} and account_id #{item.account_id}" unless item_to_formserv(item)
     end
    else
      Account.current.catalog_items.find_each(batch_size: 500) do |item|
        args[:to_db] ? sync_form_to_db(item) : item_to_formserv(item)
      end
    end
  end    

  # Public method to sync a specific derived field for a catalog item
  def sync_item_field(catalog_item, field_id)
    formserv_field = catalog_item.find_field_by(:id, field_id)
    return unless formserv_field

    field_db_sync(catalog_item, formserv_field)
    catalog_item.clear_pick_list_cache_for_dropdown_fields
  end

  private

    def item_to_formserv item
      item.bulk_update_fields(fields: fetch_fields(item, true))
        if item.errors.any?
          NewRelic::Agent.notice_error("Formserv - Form bulk update error for catalog item :::: #{item.id}  account :: #{item.account_id}and errors --> #{item.errors.full_messages}",{item_id: item.id, account: item.account_id}) unless (!item.errors.messages.dig(:fields,0).is_a?(String) && item.errors.messages.dig(:fields,0,:code) == 1002)
          return false 
        end
      true
    end

    # def all_fields item
    #   fields = item.loaned? ? loaner_fields(item.id) : permanent_fields(item.id)
    #   fields.concat(fetch_fields(item, true))
    # end

    #TODO : variables need to renamed to improve readability
    def sync_form_to_db(item)
      item.fields.each do |field|
        next unless field.custom
        sync_flag = field_db_sync(item, field)
        if sync_flag && field.has_section?
          field.fields.each do |fld|
            field_db_sync(item, fld)
          end
        end
      end
    end

    def field_db_sync(item, field)
      return if field.lookup_field? || field.multi_select_field? || field.col_type == 'static_rich_text'
      db_field = item.catalog_item_fields.detect {|db_fld| db_fld.name == field.name}
      attributes = get_db_hash(field)
      unless db_field
        return false if field.deleted?
        cus_field = item.catalog_item_fields.build(attributes)
        log_in_newrelic(cus_field, item.id, :"Item field create") and return false unless cus_field.save
        return true unless field.dependent?
        field.nested_fields.each.with_index(2) do |n_f,index| 
          n_field = cus_field.all_nested_fields.build(get_nested_hash(n_f,index))
          unless n_field.save
            log_in_newrelic(n_field, item.id, :"Nested field create")
            cus_field.destroy and return
          end
        end
      else
        attributes.except!(:col_type)
        log_in_newrelic(db_field, item.id, :"Item field update") unless db_field.update(attributes)
        return true unless field.dependent?
        field.nested_fields.each.with_index(2) do |n_f,index| 
          n_field = db_field.all_nested_fields.detect {|nested_field| nested_field.name == n_f.name}
          if n_field
            log_in_newrelic(n_field, item.id, :"Nested field update") unless n_field.update(label: n_f.label, deleted: n_f.deleted)
          else
            nes_field = db_field.all_nested_fields.create(get_nested_hash(n_f,index)) #The third level can only be created later.
            log_in_newrelic(nes_field, item.id, :"Nested field level 3 creation") unless nes_field
          end
        end
      end
      true
    end

    def log_in_newrelic field, item_id, field_action
       NewRelic::Agent.notice_error("Fserv to Db sync error :: #{field_action} :: Errors --> #{field.errors.full_messages}",{item_id: item_id, account: field.account_id, field_name: field.name })

    end

    def get_db_hash field
      hsh = {}
      hsh[:col_type] = col_type field.type
      hsh[:label] = hsh[:col_type].eql?("static_rich_text") ? field.field_options["content_name"] : field.label
      hsh[:name] = field.name
      hsh[:column_name] = field.column_name
      hsh[:field_type] = (db_field_type field.type, field.dependent?).to_s
      hsh[:required] = field.required
      hsh[:visible_in_portal] = field.field_options["visible_in_portal"]
      hsh[:deleted] = field.deleted
      hsh[:choices] = case hsh[:field_type] 
      when "custom_dropdown".freeze
        field.choices.collect {|choice| [ choice.value, choice.value ]}
      when "nested_field".freeze
        field.nested_choices
      else
        [].freeze
      end
      hsh[:field_options] = {}
      if field.field_options["date_only"].present? || field.placeholder.present?
        hsh[:field_options][:date_only] = field.field_options["date_only"].to_bool if field.field_options["date_only"].present?
        hsh[:field_options][:placeholder] = field.placeholder if field.placeholder.present?
      end
      hsh[:field_options][:visible_in_portal] = (!field.nodegroup_skip).to_s
      hsh[:field_options][:visible_in_agent_portal] = field.field_options["visible_in_agent_portal"] if hsh[:col_type].eql?("static_rich_text") && field.field_options["visible_in_agent_portal"].present?
      hsh[:field_options][:content_details] = field.label if hsh[:col_type].eql?("static_rich_text")
      hsh[:field_options][:displayed_to_requester] = field.field_options["displayed_to_requester"].to_bool if field.field_options["displayed_to_requester"].present?
      hsh[:field_options][:requester_can_edit] = field.field_options["requester_can_edit"].to_bool if field.field_options["requester_can_edit"].present?
      hsh[:field_options][:displayed_to_approver] = field.field_options["displayed_to_approver"].to_bool if field.field_options["displayed_to_approver"].present?
      hsh[:position] = field.position
      get_timestamp hsh, field
      hsh
    end

    def get_nested_hash n_f,level
      hsh = {}
      hsh[:name] = n_f.name
      hsh[:label]= n_f.label
      hsh[:column_name] = n_f.column_name
      hsh[:level] = level
      hsh[:deleted] = n_f.deleted
      get_timestamp hsh, n_f
      hsh
    end

    def get_timestamp hsh, fld
      hsh[:created_at] = Time.zone.parse fld.created_at
      hsh[:updated_at] = Time.zone.parse fld.updated_at
    end

end

