class Catalog::ItemField < ApplicationRecord
	include Catalog::ItemConstants
  include ::InstanceManagementConcerns::SandboxConcern
  include Itil::SaveModelChanges
  include Itil::FactoryReports::SchemaChangePublisher
  include ApiFormFieldMethods

	self.table_name = "catalog_item_fields"
  self.primary_key = :id

	belongs_to_account

  has_many :picklist_values, -> { order(:position) }, as: :pickable, class_name: '::Catalog::ItemPicklistValue', 
    dependent: :destroy
  has_many :nested_fields, -> { where(deleted: false).order(:level) }, class_name: 'Catalog::NestedField', 
    foreign_key: :item_field_id, dependent: :destroy
  has_many :all_nested_fields, -> { order(:level) }, class_name: 'Catalog::NestedField', foreign_key: :item_field_id, 
    dependent: :destroy
  belongs_to :item, class_name: 'Catalog::Item'
  alias_method :im_parent, :item

  before_validation :populate_choices

  validates_presence_of :label
  handle_record_not_unique(index: "index_catalog_item_fields_on_account_item_and_name", message: { name: :taken })

  scope :visible, -> { where(deleted: false) }
  scope :visible_in_portal, -> { where(visible_in_portal: true) }


  handle_sandbox_operation parent_module: 'catalog/item', parent_column: :item_id

  def dom_type
   	FIELD_CLASS[field_type.to_sym][:dom_type]
  end

  def is_nested_field?
    field_type.to_sym.eql?(:nested_field)
  end
  alias_method :dependent?, :is_nested_field?

  def levels
    nested_fields.map{ |l| { :id => l.id, :label => l.label,
      :description => l.description, :level => l.level, :position => 1,
      :type => "dropdown" } } if is_nested_field?
  end

  def level_three_present
    (nested_fields.last.level == 3) if is_nested_field?
  end

  def nested_choices_hash
    hash = {}
    self.picklist_values.includes(sub_picklist_values: [:sub_picklist_values]).each do |level1|
      hash[level1.value] = level1.sub_picklist_values.each_with_object({}) do |level2, result|
        result[level2.value] = level2.sub_picklist_values.collect(&:value)
      end
    end
    hash
  end

  def nested_choices_with_special_case(special_cases = [])
    special_cases = special_cases.collect{ |default| 
                                            Catalog::ItemPicklistValue.new(:value =>default[0]) }

    (special_cases + self.picklist_values.includes(sub_picklist_values: :sub_picklist_values)).collect{ |c|
        current_sp = [] 
        unless c.sub_picklist_values.empty? && special_cases.map(&:value).exclude?(c.value)
          current_sp = special_cases.select{ |sp| sp.value == c.value }
          current_sp = current_sp.empty? ? special_cases : current_sp
        end

        subcategory_val = (current_sp + c.sub_picklist_values).collect{ |sub_c|
          current_sp = []
          unless sub_c.sub_picklist_values.empty? && special_cases.map(&:value).exclude?(sub_c.value)
            current_sp = special_cases.select{ |sp| sp.value == sub_c.value }
            current_sp = current_sp.empty? ? special_cases : current_sp   
          end
          
          item_val = (current_sp + sub_c.sub_picklist_values).collect{ |i_c|
            [i_c.value, i_c.value]
          };
        [sub_c.value, sub_c.value, item_val ]
        };
      [c.value, c.value, subcategory_val ]
    }
  end

  def populate_choices
    return unless @choices
    if(["dropdown_blank","dropdown"].include?(self.dom_type))
      picklist_values.clear
      @choices.each_with_index do |c, index|
        if c.size > 2 && c[2].is_a?(Array)
          picklist_values.build({:value => c[0], :position => index+1, :choices => c[2]})
        else
          picklist_values.build({:value => c[0], :position => index+1})
        end
      end
    end
  end
	
  def nested_choices
    self.picklist_values.includes(sub_picklist_values: [:sub_picklist_values]).collect { |c|
      [c.value, c.value, c.sub_picklist_values.collect { |sub_c|
            [sub_c.value, sub_c.value, sub_c.sub_picklist_values.collect { |i_c| [i_c.value,i_c.value] } ] }
      ]
    }
  end

  def nested_levels
    nested_fields.map{ |l| { :id => l.id, :label => l.label,
      :name => l.name, :level => l.level, :field_type => "nested_child", :column_name => l.column_name } } if is_nested_field?
  end
  alias_method :nested_level_json, :nested_levels

  def html_unescaped_choices(mod = nil)
    case field_type
     when "custom_dropdown", "nested_field" then
       picklist_values.collect { |c| [CGI.unescapeHTML(c.value), c.value] }
     else
       []
    end
  end

  def choices=(c_attr)
    @choices = c_attr
  end

  def schedule_reset_job
    delete_column_array = [self.column_name]
    self.nested_fields.each do |nf| 
      delete_column_array << nf.column_name
    end
    SidekiqWorker.enqueue(NullifyCustomFields::CatalogItem,{:item_field_id => self.id, :col_array => delete_column_array,
      :dom_type => self.dom_type})
  end

  def choices(item = nil)
    case field_type
      when "custom_dropdown" then
        picklist_values.collect { |c| [c.value, c.value] }
      else
       []
    end
  end

  def to_mob_json(options = {})                    
       options[:except] = [:account_id, :column_name, :col_type]
       options[:methods] = [:choices ,:dom_type,:nested_levels,:nested_choices]
       options[:tailored_json] = true
       json_str = as_json options      
  end
  
  def as_json(options = {})
    return super options unless options[:tailored_json].blank?
    options[:include] = {:nested_fields => {:except => [:account_id,:column_name]}}
    options[:except] = [:account_id, :column_name, :col_type]
    options[:methods] = [:choices]
    options[:methods] = [:nested_field_choices] if field_type == "nested_field"
    json_hash = super options
    json_hash["item_field"]
  end

  def nested_field_choices
    self.picklist_values.collect { |c|
      [c.value, c.value, c.sub_picklist_values.collect { |sub_c|
            [sub_c.value, sub_c.value, sub_c.sub_picklist_values.collect { |i_c| [i_c.value,i_c.value] } ] }
      ]
    }
  end
	
  #Added to ticket custom reports for SR
  def nested_choices_for_reports special_cases = []
    special_cases = special_cases.collect{ |default| Catalog::ItemPicklistValue.new(:value => "0" ,:id => default[0]) }
    (special_cases + self.picklist_values.includes(sub_picklist_values: :sub_picklist_values)).collect { |c|
      [c.id || "0", c.value, (special_cases + c.sub_picklist_values).collect { |sub_c|
            [sub_c.id || "0", sub_c.value, (special_cases + sub_c.sub_picklist_values).collect { |i_c| [i_c.id || "0", i_c.value] } ] }
      ]
    }
  end

  def field_options
    val = read_attribute(:field_options)
    val.is_a?(String) ? JSON.parse(val) : val
  end

  def field_options=(value)
    write_attribute(:field_options, value.to_json) unless value.nil?
  end

  # overriden to prevent 'acts_as_list' method usage from Itil::CustomFieldMethods 
  def insert_at(position)
  end

  def placeholder
    field_options["placeholder"] if field_options
  end

  def is_date_only?
    field_options["date_only"] if field_options
  end

  def nodegroup_skip
    (field_options.blank? || field_options["visible_in_portal"].blank?) ? false : !field_options["visible_in_portal"].to_bool
  end
	
  #Mimicking the type column of formserv fields
	def type
		f_type = field_type.to_sym
		case f_type 
		when :custom_date
			Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time]
		when :custom_number 
			Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number]
		when :nested_field
			Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown]
		else
			Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[f_type]
		end
  end

  def api_name(nested = false)
    range_end = (!Current.private_api? || name.ends_with?("_#{Account.current.id}")) ? -2 : -1 # For Public APIs we are always removing the suffix for now
    @api_name ||= format_api_name(name, 0, range_end)
  end

end
