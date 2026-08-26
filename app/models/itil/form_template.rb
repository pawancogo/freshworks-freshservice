class Itil::FormTemplate < ApplicationRecord

  include Search::ElasticSearchIndex
  include Helpdesk::Accessible::ElasticSearchMethods
  include ::Itil::Template
  include Itil::LookupMethods
  include ::UtilityConcerns::CentralService
  include Workspace::ModelMethods
  include ::Itam::CmdbRequestsAssociation

  TOTAL_SHARED_TEMPLATES = 800

  has_many_attachments

  has_many_cloud_files

  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  after_commit :update_es_index, on: [:create, :update], if: :is_parent_template?
  after_commit :remove_es_document, on: :destroy, if: :is_parent_template?

  has_one :accessible, class_name: 'Helpdesk::Access', as: 'accessible', dependent: :destroy

  has_many :cmdb_requests, class_name: "Cmdb::Request", as: 'requestable', dependent: :destroy

  has_many :config_items, -> { where(deleted: false, disabled: false) }, class_name: "Cmdb::ConfigItem", 
    through: :cmdb_requests, source: :item

  has_many :chn_planning_templates, class_name: 'Itil::FormTemplate', foreign_key: :parent_template_id, dependent: :destroy

  xss_sanitize only: [:name, :description, :data_description_html], full_sanitizer: [:name, :description ], html_sanitize: [:data_description_html]

  accepts_nested_attributes_for :accessible, :cmdb_requests, :attachments, :chn_planning_templates
  alias_attribute :helpdesk_accessible, :accessible
  delegate :groups, :users, :visible_to_me?,:visible_to_only_me?, to: :accessible

  central_publishable central_target: :form_template, blueprint: Itil::FormTemplateBlueprint

  validate :validate_unique_name, on: [:create, :update], if: :name_changed?

  INCLUDE_ASSOCIATIONS_BY_CLASS = {
    Itil::FormTemplate => { 
      include: [
        { accessible: [:group_accesses]}
      ]
    }
  }

  def to_esv2_json
    return unless is_parent_template?
    only_parameters = [:account_id, :name, :template_type]
    only_parameters << :workspace_id
    as_json(root: false,
            tailored_json: true,
            only: only_parameters,
            methods: [:es_access_type, :es_group_accesses]).to_json
  end
  
  def sanitize_template_data data_hash
    data_hash = ms_template_format data_hash
    sanitize_hash_values data_hash
  end

  def cmdb_requests_attributes=(req_attr)
    item_ids = req_attr["item_ids"].is_a?(Array) ? req_attr["item_ids"] : req_attr["item_ids"].split(",").uniq.reject {|a| a.blank?}
    associated_item_ids = self.cmdb_requests.map(&:item_id)
    item_ids.each do |req_id|
        self.cmdb_requests.build(:item_id => req_id) unless associated_item_ids.include?(req_id.to_i)
    end
  end

  def device42_cmdb_requests_attributes=(req_attr)
    filtered_requests = Itam::Cmdb::RequestsBuilder.new(req_attr, device42_cmdb_requests).collect_new_requests
    filtered_requests.each { |attrs| device42_cmdb_requests.build(attrs) }
  end

  def is_parent_template?
    parent_template_id == 0
  end

  def field_value(field_name)
    data = template_data[field_name.to_s]
    field = Account.current.safe_send("#{module_name}_fields_from_cache").detect { |field| field.name == field_name }
    return data unless field
    if data.present? && field && field.multi_select_field?
      data = multi_select_field_values(data)
    elsif data.present? && field && field.all_lookup_field?
      multi_drop = field.multi_lookup_field?
      data = data.split(',') if multi_drop
      data = lookup_field_values(field, data, multi_drop) if field
    end
    data
  end

  def field_display_name
    name.split('_')[0..-2].join('_')
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  private

  def multi_select_field_values(field_data)
    field_data = field_data.split(",").map(&:to_i)
    return [] unless field_data.present?
    picklist_module = module_name.eql?(:ticket) ? 'Helpdesk::PicklistValue' : 'Itil::PicklistValue'
    options_map = ActiveRecord::Base.const_get(picklist_module).values_by_display_ids(field_data).each_with_object({}) {  |key, hash| hash[key.display_id] = key.value }
    resolved_data = []
    field_data.each do |val|
      next unless options_map[val]
      resolved_data << { id: val, text: CGI.unescapeHTML(CustomTranslate.label(options_map[val])) }
    end
    resolved_data
  end

  def ms_template_format(data)
    data.each do |key, value|
      if(key.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown']) && value.is_a?(Array))
        data[key] = value.reject { |e| e.to_s.empty? }.join(",")
      end
    end
  end

  def module_name
    PARENT_TEMPLATES.invert[template_type]
  end

  def sanitize_hash_values(inputs_hash)
    inputs_hash.each do |key, value|
      next if (key == "description_html" || value.blank? || [true,false].include?(value))
      inputs_hash[key] = sanitize_value(value)
    end
  end

  def validate_unique_name
    return if module_name.blank?
    name_present = uniq_item_name?("#{module_name}_templates")
    return unless name_present
    raise ActiveRecord::RecordNotUnique.new(:duplicate_value)
  end
end
