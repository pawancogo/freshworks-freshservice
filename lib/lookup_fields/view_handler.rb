# frozen_string_literal: true
module LookupFields::ViewHandler
  class << self
    include ApplicationHelper
    include LookupFields::Constants
    include Itil::BusinessObject::Helpers
    include Itil::BusinessObject::Fields
    include LookupFields::HandlerMethods
    USER_WHITELISTED_FIELDS = %w( description address department reporting_manager )
    BO_DOM_TYPE = { custom_number: :NUMBER, custom_dropdown: :DROPDOWN, custom_text: :TEXT, nested_field: :SECTION }
    USER_CUSTOM_TEXT_DOM = %i(custom_phone_number custom_url custom_paragraph)
    NOT_SUPPORTED_FIELDS = %w(DATE DATE_TIME PARAGRAPH)
    IGNORE_FIELD_LIST = { 'ticket' => %w(default_description default_type custom_paragraph custom_date custom_url custom_content default_planned_start_date default_planned_end_date default_planned_effort) }
    ITAM_FILTERS_MODEL = %w(type_id physicalsubtype_id virtualsubtype_id application_type_id)

    # DATA_SOURCES example: [id, datasource, filters_supported, datasource_class, account_association]
    def translated_data_sources(module_name = nil)
      data_sources = Account.current.features_included?(:cmdb) ? fetch_datasources('data_sources', module_name).reject { |ds| ds if ds[0].in?(ASSET_TYPE_FIELD_SUPPORTED_DATA_SOURCES) } : fetch_datasources('data_sources_without_assets', module_name)
      data_sources = apply_feature_based_filter(data_sources)
      Hash[data_sources.map { |ds| [ds[0], ds[3].constantize.translated_key(ds[1].to_s) ] }]
    end

    def translated_data_sources_based_on_controller(controller_name, module_name = nil)
      is_from_catalog_items_controller = (controller_name == 'Catalog::ItemsController')
      has_cmdb_access = Account.current.ham_enabled?

      return translated_data_sources(module_name) unless itam_powered_from_d42? && is_from_catalog_items_controller && has_cmdb_access

      data_sources_without_assets = (DATA_SOURCES_WITHOUT_ASSETS.map { |ds| [ds[0], ds[3].constantize.translated_key(ds[1].to_s) ] });
      itam_data_sources = [['d42_inventory', I18n.t('lookup_fields.data_src.d42_inventory')], [11, I18n.t('lookup_fields.data_src.itam_business_services')]];
      Hash[data_sources_without_assets + itam_data_sources]
    end

    def apply_feature_based_filter(data_sources)
      data_sources.reject do |ds|
        FEATURE_BASED_DATA_SOURCES.any? do |feature, sources|
          !Account.current.features_included?(feature) && sources.include?(ds[1])
        end
      end
    end

    # DATA_SOURCES For TCPR Field Manager - Global and local modules
    def translated_data_sources_tcpr_module(module_name = nil)
      data_sources = fetch_datasources('data_sources_without_assets', module_name)
      data_sources = fetch_datasources('data_sources', module_name).reject { |ds| ds if ds[0].in?(ASSET_TYPE_FIELD_SUPPORTED_DATA_SOURCES) } if Account.current.features_included?(:cmdb) && (Workspace.single_workspace_mode || !Workspace.current.try(:global_workspace?))
      data_sources = apply_feature_based_filter(data_sources)
      Hash[data_sources.map { |ds| [ds[0], ds[3].constantize.translated_key(ds[1].to_s) ] }]
    end

    def translated_data_sources_asset_module
      data_sources = DATA_SOURCES_FOR_ASSETS
      Hash[data_sources.map { |ds| [ds[0], ds[3].constantize.translated_key(ds[1].to_s) ] }]
    end

    # DATA_SOURCES example: [id, datasource, filters_supported, datasource_class, account_association]
    def datasource_conditions(module_name = nil)
      @module = module_name
      sources = fetch_datasources('data_sources', @module)
      Hash[sources.map { |ds| [ds[0], { label: ds[3].constantize.translated_key(ds[1].to_s), filters: filter_conditions(ds[3].constantize, ds[1]) }] }]
    end

    def business_object_sources
      business_objects = Account.current.old_sandbox? ? Workspace.bound_identifier.business_objects : Workspace.current.business_objects # Account.current is returned for global ws and Workspace for local ws
      business_objects.where(id_field: true).each_with_object({}) { |obj, hash| hash[obj.id] = {name: obj.title, type: 'business_object'} }
    end

    def bo_emp_onb_offb_sources
      Account.current.business_objects.where(id_field: true).each_with_object({}) { |obj, hash| hash[obj.id] = {name: obj.title, type: 'business_object'} }
    end

    def business_object_filters(datasource_id, module_name, item_id = nil, actor_id = nil)
      @workspace_context = nil
      @catalog_item_cache = nil
      @cust_field = Account.current.contact_form.custom_contact_fields
      bo_id = datasource_id.split('_').last
      business_object = Account.current.business_objects.find_by(id: bo_id.to_i) || {}
      # Conditions on UI shall not be rendered for asset module
      return { label: business_object.title, filters: [] } if module_name.eql?('asset')
      set_form_fields(module_name, item_id, actor_id, business_object.workspace_id)
      lego_object = load_bo(bo_id.to_i)
      # Populating all custom objects(local), so passing Account.current to fetch all fields.
      workspace = Account.current.workspaces_from_cache_by_display_ids[business_object.workspace_id]
      values = choices_for_entity(lego_object, workspace: @service_item.try(:workspace) || workspace || Account.current)
      data = { label: business_object.title, filters: business_object_filters_values(values, module_name).compact }
      data[:eob_actor] = actor_id  if module_name.eql?('employee_onboarding')
      data
    end

    def set_form_fields(module_name, item_id, actor_id, workspace_id)
      @form_fields = []
      if module_name.eql?('employee_onboarding')
        @service_item = Account.current.employee_onboarding_form.actor_form(actor_id.to_i)
        @form_fields = @service_item&.fields
      elsif LookupFields::Constants::CUSTOM_LOOKUP_SUPPORTED_MODULES_MAPPING.key?(module_name) && Account.current.custom_lookup_supported_for?(module_name)
        workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id]
        @form_fields = module_name.eql?('ticket') ? workspace.active_ticket_fields_from_cache : workspace.safe_send("#{module_name}_fields_from_cache")
      elsif module_name.eql?('service_catalog')
        # rubocop:disable Cop/CopDisableFinder, ThreadSafety/ClassInstanceVariable
        @service_item = Account.current.catalog_items.active.find_by(id: item_id.to_i)
        # rubocop:enable Cop/CopDisableFinder, ThreadSafety/ClassInstanceVariable
        @form_fields = @service_item&.all_agent_fields
      end
    end

    def get_datasource_value(datasource, object_id)
      datasource_class = (DATA_SOURCE_CLASSES[datasource] || ITAM_DATA_SOURCE_CLASSES[datasource])&.constantize
      datasource_token = DATA_SOURCES_TOKEN_BY_KEY[datasource] || ITAM_DATA_SOURCES_TOKEN_BY_KEY[datasource]
      datasource_class.lookup_value(object_id, datasource_token)
    end

    def get_datasource_value_with_ws(datasource, object_id)
      datasource_class = DATA_SOURCE_CLASSES[datasource].constantize
      datasource_token = DATA_SOURCES_TOKEN_BY_KEY[datasource]
      datasource_class.lookup_value_with_ws(object_id, datasource_token)
    end

    # To return the id for the Lookup field
    def get_datasource_data(datasource, object_value)
      datasource_class = DATA_SOURCE_CLASSES[datasource].constantize
      datasource_token = DATA_SOURCES_TOKEN_BY_KEY[datasource]
      datasource_class.lookup_data(object_value, datasource_token)
    end

    private

    def filter_conditions(datasource_class, persona = nil)
      datasource_class.supported_view_filters(persona, @module).map do |filter|
        model =
          if LookupFields::Constants::ITAM_DATA_SOURCES_BY_TOKEN.key?(persona) && ITAM_FILTERS_MODEL.include?(filter.to_s)
            prefix = persona.to_s.remove('itam_')
            "#{prefix}_#{filter.to_s.remove('_id')}"
          else
            filter.to_s.remove('_id')
          end
        {
        name: filter.to_s,
        model: model,
        autocomplete: WorkspaceStrategies::Helpers::Autocomplete.fetch(:autocomplete_fields, @module, persona).include?(filter.to_s),
        label: datasource_class.translated_key(filter.to_s.remove('_id')),
        field_type: "default_#{filter.to_s.remove('_id')}",
        link: link_generator(filter, persona)
      } end
    end

    def business_object_filters_values(lego_object, module_name)
      lego_object['fields'].map do |filter|
        next if NOT_SUPPORTED_FIELDS.include?(filter['type'])
        if filter['visible'] == true
          source_id = filter['field_options']['source_id']
          source_type = source_id.nil? ? '' : (co_dropdown_field?(filter) || dependent_bo_field?(filter)) ? DD_SOURCE_NAME_BY_ID[source_id.to_i] : LOOKUP_NAME_BY_ID[source_id.to_i]
          filter_hash = filter
          filter_hash[:field_type] = dependent_bo_field?(filter) ? 'nested_field' : filter['type']
          filter_hash[:link] = link_generator(source_type)
          filter_hash[:autocomplete] = autocomplete_value(filter)
          filter_hash[:field_option] = filter['field_options']
          filter_hash[:choices] = business_object_filter_choices(filter, source_type, module_name)
          if  dependent_bo_field?(filter)
            filter_hash[:nested_choices] = filter['choices']
            filter_hash[:fields] = filter['fields']
            filter_hash[:nested_label] = filter['meta']
          end
          filter_hash
        end
      end
    end

    def business_object_filter_choices(filter, source_type, module_name)
      entity_source_id = filter['field_options']['source_id'].to_i
      filter_choice = {}
      filter['choices'].each do |choice|
        choice_hash = choice.deep_symbolize_keys
        filter_choice[choice_hash[:id]] = choice_hash[:value]
      end if bo_filter_dropdown_choices?(filter, entity_source_id)
      filter_choice.merge!(Account.current.cmdb_locations.pluck(:id, :name).to_h) if source_type == :location
      filter_choice['choices'] = fetch_filter_choice(filter, source_type, module_name)
      filter_choice
    end

    def autocomplete_value(filter)
      (filter['type'].eql?('AUTO_COMPLETE') || filter['type'].eql?(FIELD_TYPES[:relationship])) && filter['field_options']['field_type']&.to_i == 1 && LOOKUP_NAME_BY_ID[filter.dig('field_options', 'source_id').to_i] != :location
    end

    def add_user_choices?(filter, source_type, module_name)
      return false if Account.current.custom_lookup_supported_for?(module_name) && co_dropdown_field?(filter)
      filter['type'].eql?('TEXT') || filter['type'].eql?('NUMBER') || filter['type'].eql?('AUTO_COMPLETE') || filter['type'].eql?(FIELD_TYPES[:dropdown]) || filter['type'].eql?(FIELD_TYPES[:relationship]) || source_type == :agent || source_type == :requester
    end

    def fetch_filter_choice(filter, source_type, module_name)
      choices = []
      choices.push({ 'label':  I18n.t('enter') + ' ' + I18n.t("admin.workflow.dialog.#{filter['type'].downcase}"), 'type': filter['type'], 'name': 'enter_input', 'choices': []}) if filter['type'].eql?('TEXT') || filter['type'].eql?('NUMBER')
      item_choices = form_field_choices(filter, source_type, module_name) if @service_item.present?
      module_field_choices = form_field_choices(filter, source_type, module_name) if Account.current.custom_lookup_supported_for?(module_name)
      user_fields = user_choices(filter, source_type, module_name)
      choices.push({ "name": "item_fields", "label":  I18n.t("js_translations.business_rules.filter_component.service_request"), "choices": item_choices }) if item_choices.present?
      choices.push({ "name": "current_user", "label":  I18n.t("js_translations.business_rules.filter_component.current_user"), "choices": user_fields }) if user_fields.present?
      choices.push({ "name": "#{module_name}_fields", "label":  I18n.t("js_translations.#{module_name}_field"), "choices": module_field_choices }) if module_field_choices.present?
      choices
    end

    def form_field_choices(filter, source_type, module_name)
      return {} if @form_fields.blank?
      form_choices = {}
      @form_fields.each do |field|
        next if ignore_field?(field, module_name)
        field_name = field.try(:field_name) || field.try(:name)
        form_choices[field_name] = translate_label(field) if allowed_field?(field, filter, source_type, module_name)
      end
      default_item_filters(form_choices) if filter['type'].eql?("NUMBER") && module_name.eql?('service_catalog') && @service_item.is_a?(Catalog::Item)
      form_choices
    end

    def bo_lookup_field(source_type, field)
      source_type == :custom_object && field.bo_lookup?
    end

    def allowed_field?(field, filter, source_type, module_name)
      filter['type'].eql?(FIELD_TYPES[:text]) || number_field?(field, filter['type'], module_name) || source_type.eql?(field.name.to_sym) || feasible_field?(source_type, field.data_source, field, filter) || (co_dropdown_field?(filter) && supported_dropdown_field?(filter, field, module_name))
    end

    def feasible_field?(source_type, data_source, field, filter)
      return false if dependent_bo_field?(filter)
      data_source = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[data_source]
      bo_lookup_field(source_type, field) || "#{source_type.to_s}s" == data_source.to_s || ((source_type == :requester || source_type == :agent) && (data_source == :all_users || data_source == :requesters) )
    end

    def ignore_field?(field, module_name)
      field.deleted? || (IGNORE_FIELD_LIST.key?(module_name) && IGNORE_FIELD_LIST[module_name].include?(field.field_type.to_s))
    end

    def number_field?(field, filter_type, module_name)
      filter_type.eql?(FIELD_TYPES[:number]) && (field.is_a?(Catalog::ItemFormField) || (Account.current.custom_lookup_supported_for?(module_name) && (field.is_a?(Helpdesk::TicketField) || field.is_a?(Itil::ChangeField)) && field.field_type.eql?('custom_number')))
    end

    def translate_label(field)
      field.is_a?(Helpdesk::TicketField) ? (field.field_type.eql?('default_requester') ? I18n.t('requester_email') : field.get_label_name(field)) : CustomTranslate.label(field.label)
    end

    def default_item_filters(item_choices)
      item_choices.merge!({cost: I18n.t('catalog.item.cost'), delivery_time: I18n.t('catalog.category.item.estimated_delivery'), quantity: I18n.t('catalog.service_request.form.quantity')})
      item_choices.merge!({location_id: I18n.t('general.location'), from_date: I18n.t('general.from'), to_date: I18n.t('general.to')}) if @service_item.loaned?
      item_choices
    end

    def supported_dropdown_field?(filter, field, module_name)
      if Account.current.custom_lookup_supported_for?(module_name) && (field.is_a?(Helpdesk::TicketField) || field.is_a?(Itil::ChangeField))
        filter['field_options']['field_id'].to_i == field.id
      else
        field.field_type.eql?('custom_dropdown')
      end
    end

    def user_choices(filter, source_type, module_name)
      return unless add_user_choices?(filter, source_type, module_name)
      user_choices = {}
      user_choices = {
        email:  I18n.t('user.email'),
        name:  I18n.t('user.name'),
        reporting_manager_id: I18n.t('user.reporting_manager')
      } if [:requester, :agent].include?(source_type)
      user_choices = {
        time_zone:  I18n.t('portal.common.time_zone'),
        language:  I18n.t('portal.common.language'),
      } if ![:requester, :agent].include?(source_type) && co_dropdown_field?(filter)
      user_choices = {
        name:  I18n.t('user.name'),
        job_title: I18n.t('user.job_title')
      } if filter['type'].eql?('TEXT')
      user_choices = {
        location: I18n.t('user.location')
      } if source_type == :location
      user_choices.merge!(add_user_custom_filters(filter, source_type)) if ![:requester, :agent].include?(source_type)
      user_choices
    end

    def add_user_custom_filters(filter, source_type)
      return {} unless @cust_field.present?
      user_hash = {}
      @cust_field.each do |field|
        if BO_DOM_TYPE[field.field_type.to_sym] == filter['type'].to_sym || (co_dropdown_field?(filter) && field.field_type == :custom_dropdown) || (USER_CUSTOM_TEXT_DOM.include?(field.field_type) && filter['type'].eql?("TEXT"))
          user_hash[field[:name]] = RailsFullSanitizer.sanitize(field[:label])
        end
      end
      user_hash
    end

    def co_dropdown_field?(filter)
      (filter['type'].eql?('AUTO_COMPLETE') || filter['type'].eql?(FIELD_TYPES[:dropdown])) && filter['field_options']['field_type'].eql?(FIELD_OPTIONS_FIELD_TYPE[:drop_down].to_s)
    end

    def link_generator(filter, persona = nil)
      case filter
      when :department_id
        Account.current.features_included?(:department_search) ? '/search/autocomplete/departments?q=' : "#{LOOKUP_CONDITION_LINK}department&q="
      when :department
        Account.current.features_included?(:department_search) ? '/search/autocomplete/departments?q=' : "#{LOOKUP_CONDITION_LINK}department&q="
      when :location, :location_id
        WorkspaceStrategies::Helpers::Lookup.fetch(:location_link_generator, @module)
      when :requester_group, :requester_group_id
        WorkspaceStrategies::Helpers::Lookup.fetch(:requester_group_link_generator, @module)
      when :type, :type_id, :application_type, :application_type_id
        WorkspaceStrategies::Helpers::Lookup.fetch(:type_link_generator, persona)
      when :physicalsubtype, :physicalsubtype_id
        WorkspaceStrategies::Helpers::Lookup.fetch(:physicalsubtype_link_generator, persona)
      else
        static_links[filter] || "#{LOOKUP_CONDITION_LINK}#{filter.to_s.remove('_id')}"
      end
    end

    private

    def static_links
      {
        asset: '/cmdb/items/itil_dialog_search.json?sSearch=',
        requester: '/search/autocomplete/requesters?q=',
        agent: '/search/autocomplete/agents?q=',
        service_item: '/search/autocomplete/catalog_items.json?q=',
        group: '/search/autocomplete/agent_groups?q=',
        cab: '/search/autocomplete/cabs?q=',
        custom_object: '/search/autocomplete/custom_objects?q='
      }
    end

    def current_account
      curr_account
    end

    def dependent_bo_field?(filter)
      [FIELD_OPTIONS_FIELD_TYPE[:dependent_dd], FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd]].include?(filter.dig('field_options', 'field_type')&.to_i)
    end

    # Flag-gated condition for iterating dropdown choices in business_object_filter_choices.
    # When flag is ON: uses field-type checks (co_dropdown_field?/dependent_bo_field?) which are immune to source_id collisions between DROP_DOWN_SOURCE and LOOKUP_SOURCE.
    # When flag is OFF: uses original DD_SOURCE_NAME_BY_ID check but excludes :service_catalog_shared_fields (id: 6) to avoid collision with Location (LOOKUP_SOURCE id: 6).
    def bo_filter_dropdown_choices?(filter, entity_source_id)
      if Account.current.itsm_custom_object_shared_fields?
        (co_dropdown_field?(filter) || dependent_bo_field?(filter)) && filter['choices'].present?
      else
        DD_SOURCE_NAME_BY_ID[entity_source_id].present? && DD_SOURCE_NAME_BY_ID[entity_source_id] != :service_catalog_shared_fields && filter['choices'].present?
      end
    end
  end
end
