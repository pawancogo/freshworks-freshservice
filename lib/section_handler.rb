class SectionHandler

  SECTION_ACTIONS = ["save", "delete"].freeze
  SECTION_TYPE = ["existing", "new"].freeze

  BASE_FIELD_CLASS = { :helpdesk => "Helpdesk::TicketField", :itil => "Itil::CustomFormField" }.freeze

  # Aligns section JSON field_name with Helpdesk::TicketField#strip_label (Itil::FieldLabelHelper)
  # so hash lookups and @inv_sec_fields cleanup cannot miss on leading/trailing whitespace.
  def self.normalize_section_label_for_lookup(label)
    label.to_s.strip
  end

	def initialize(mod_name, inv_fields)
		@mod_name = mod_name.downcase
    @inv_fields = inv_fields
	end

  def fetch_fields_with_sections sections_data, account
    #sections_data order - 1)existing,2)new_sections -> based on the created order 
    parent_field_ids, del_sections, curr_sections, section_fields = {}, {}, {}, {}
    section_field_ids = section_scoper(account).map(&:field_id).uniq
    parent_field_ids[SECTION_TYPE[0]] = field_scoper(account).where(id: section_field_ids).collect(&:id)
    parent_field_ids[SECTION_TYPE[1]] = []
    sections_data.each do |sec|
      sec.symbolize_keys!
      parent_field_id = sec[:parent_field_id].to_i
      section_fields[parent_field_id] ||= []
      #fetching sec_fields that are new & existing custom_field - excluding untouched sf and moved sf
      sec[:section_fields].reject { |sf| sf[:field_name.to_s].nil? }.each { |sec_f| section_fields[parent_field_id].push(self.class.normalize_section_label_for_lookup(sec_f[:field_name.to_s])) }

      if sec[:id].present?#exising sections
        if sec[:action] == SECTION_ACTIONS[1]#delete
          del_sections[parent_field_id] ||= []
          del_sections[parent_field_id].push(sec[:id])
        else#save or untouched
          curr_sections[parent_field_id] ||= []
          curr_sections[parent_field_id].push(sec[:id])
        end
      elsif sec[:action] == SECTION_ACTIONS[0]#new sections - on reaching here, all deleted secs ll b taken up in del_sections hash 
        if valid_section?(parent_field_ids, parent_field_id, del_sections)
          parent_field_ids[SECTION_TYPE[1]].push(parent_field_id) 
        else
          curr_sections[parent_field_id] ||= []
          curr_sections[parent_field_id].push(sec[:id])
        end
      end
    end
    del_sections.each do |tf_id, arr|#validation to check dat tkt_field has some othr sections before being deleted
      parent_field_ids[SECTION_TYPE[0]].delete(tf_id) if curr_sections[tf_id].blank?
    end
    [section_fields, @fields_id_with_sections = (parent_field_ids[SECTION_TYPE[0]] | parent_field_ids[SECTION_TYPE[1]])[0...section_limit]]
  end

	def process_sections(sec_params,account)
    sec_params.each do |sec|
      sec.symbolize_keys!
      if (action = sec.delete(:action)).present? && SECTION_ACTIONS.include?(action)
        send("#{action}_section_data",account,sec)
      end
    end
  end

    private

    def section_scoper acc
      acc.public_send("#{@mod_name}_sections")
    end

    def field_scoper acc
      acc.public_send("#{@mod_name}_fields")
    end

    def field_scoper_ordered_by_created_date(acc)
      acc.public_send("#{@mod_name}_fields").except(:order).order(:created_at)
    end

    def find_section(account, id)
      section_scoper(account).find_by(id: id)
    end

    def save_section_data(account,sec)
      return unless @fields_id_with_sections.include?(sec[:parent_field_id].to_i)
      ActiveRecord::Base.transaction do# to handle sec_field & sec_picklist destroy which happens ahead of section.save
        section = sec[:id].nil? ? section_scoper(account).build(:field_id => sec[:parent_field_id]) 
        													: find_section(account, sec[:id])
        section.label = sec[:label]
        build_section_picklist_mappings(section, 
                                        sec[:picklist_ids],
                                        sec[:parent_field_id],
                                        account) unless sec[:picklist_ids].nil?
        return unless section.section_picklist_mappings.present?
        build_section_fields(account,
                             section,
                             sec[:section_fields]) unless sec[:section_fields].nil?
        @inv_fields.push(section) and return unless section.save
      end
    end

    def build_section_picklist_mappings(section,picklist_ids, field_id, account)
      # We don't get the id of the picklist_mapping from the UI
      # We only get [{:picklist_value_id => 1}, {:picklist_value_id => 2}]
      # Supposedly, since it increases load on the browser
      # Need to change
      pl_values = field_scoper(account).find_by(id: field_id).picklist_values.map(&:id)
      pl_mappings = section.section_picklist_mappings
      db_ids = pl_mappings.map(&:picklist_id)
      ui_ids = picklist_ids.map {|p| p["picklist_value_id"].to_i}
      (ui_ids - db_ids).each do |id|
        section.section_picklist_mappings.build(:picklist_id => id, :picklist_type => get_picklist_type) if pl_values.include?(id)
      end
      (db_ids - ui_ids).each do |id|
        pl_val = pl_mappings.find { |p| p.picklist_id == id }
        pl_val.destroy if pl_val
      end
    end

    def build_section_fields(account,section,section_fields)
      sec_fields = section.section_fields
      base_field_ids = sec_fields.map(&:base_field_id)
      section_fields.each do |sec_field|
        sec_field.symbolize_keys!
        if sec_field[:action] == "delete"
          field = find_section_association(sec_fields, sec_field[:id])
          field.destroy if field
        elsif sec_field[:id].nil?
          # for newly created section fields, sec_field[:id] will be nil
          curr_field_type = sec_field.delete(:field_type)
          if sec_field[:field_id].nil?
            curr_field_label = self.class.normalize_section_label_for_lookup(sec_field[:field_name])
            # for non english fields, name will be random En string. So used label instead of name
            invalid_field = @inv_fields.find { |f| self.class.normalize_section_label_for_lookup(f.label) == curr_field_label && f.section_field? }
            if invalid_field.present?
              index = @inv_fields.index(invalid_field)
              invalid_field.field_options["section"] = false
              @inv_fields[index] = invalid_field
              next
            end
            # for non english fields, name will be random En string. So used label instead of name
            field_id = tkt_field_label_id_hash(account)[curr_field_label]
          else
            # existing fields updated to be moved as section fields
            field_id = sec_field.delete(:field_id)
          end
          sec_field[:base_field_id] = field_id
          sec_field[:base_field_type] = get_field_class
          sec_field.slice!(*Import::CustomField::SECTION_FIELD_ACCESSIBLE_KEYS)
          section.section_fields.build(sec_field) if sec_field[:base_field_id].present? &&
                      !base_field_ids.include?(sec_field[:base_field_id])
        elsif (field = find_section_association(sec_fields, sec_field[:id]))
          field.position = sec_field[:position]
        end
      end
    end

    def find_section_association(association, id)
      association.find { |a| a.id == id }
    end

  def tkt_field_label_id_hash(account)
    # ordered by created_at to return the most recent created duplicate field, in case of non English
    @tkt_field_label_id_hash ||= field_scoper_ordered_by_created_date(account).reject { |f| f.id.nil? }.each_with_object({}) do |k, hash|
      hash[self.class.normalize_section_label_for_lookup(k.label)] = k.id
    end
  end

    def delete_section_data(account,sec)
      section = find_section(account, sec[:id])
      section.destroy unless section.nil?
    end

    def get_picklist_type
    	ticket_section? ? Helpdesk::SectionPicklistValueMapping::PICKLIST_TYPE[:helpdesk]
                        : Helpdesk::SectionPicklistValueMapping::PICKLIST_TYPE[:itil]
    end

    def get_field_class
    	ticket_section? ? BASE_FIELD_CLASS[:helpdesk] : BASE_FIELD_CLASS[:itil]
    end

    def section_limit
      ticket_section? ? Helpdesk::TicketField.section_limit : Helpdesk::TicketField::SECTION_LIMIT
    end

    def ticket_section?
      @mod_name.to_sym.eql?(:ticket)
    end

    def field_name(label,account)
	    invalid_start_char = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "_", " "]
	    label = label.gsub(/[^ _0-9a-zA-Z]+/,"")
	    label = "cf_" + label if invalid_start_char.index(label[0])
	    "#{label.strip.gsub(/\s/, '_').gsub(/\W/, '').downcase}_#{account.id}".squeeze("_")
  	end

    def valid_section?(parent_field_ids, parent_field_id, deleted_secs)
      combined_parent_field_ids = (parent_field_ids[SECTION_TYPE[0]] | parent_field_ids[SECTION_TYPE[1]])
      !combined_parent_field_ids.include?(parent_field_id) &&
      (combined_parent_field_ids).length < (section_limit + deleted_secs.count)
      #adding deleted_secs.count ->to avoid rejectn of new_sections with del_sec_ids taking up the space of val_arr
    end

end