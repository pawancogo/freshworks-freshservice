# frozen_string_literal: true
class AgentFieldsController < ApiApplicationController
  include AgentConstants

  before_action :validate_url_params, only: [:index]

  def index
  super
  view = (private_api? && !current_account.old_sandbox?) ? :private_api : :public_api
  @json_response = AgentFieldBlueprint.render(@agent_fields, view: view, root: :agent_fields, current_account: Account.current)
  sideload_associations if @include_validation.include_array.present?
  if !current_account.old_sandbox? && @include_validation.include_array&.include?('user_field_groups')
    json_hash = JSON.parse(@json_response)
    user_field_group_view = private_api? ? :private_api : :basic
    json_hash['user_field_groups'] = JSON.parse(UserFieldGroupBlueprint.render(@field_groups, view: user_field_group_view))
    @json_response = json_hash.to_json
  end
  render "/json_response"
  end

  private

    def scoper
      if current_account.old_sandbox?
        agent_fields = generate_field_hash(AGENT_FIELDS_FOR_ALL)
        agent_fields.concat(generate_field_hash(AGENT_TIME_ZONE)) if current_account.features_included?(:multi_timezone)
        agent_fields.concat(generate_field_hash(AGENT_TIME_FORMAT))
        agent_fields.concat(generate_field_hash(AGENT_LANGUAGE)) if current_account.features_included?(:multi_language)
        agent_fields.concat(generate_field_hash(AGENT_GAMIFICATION)) if current_account.has_features?([:gamification, :gamification_enable])
        agent_fields.concat(construct_custom_field_mapping(current_account.contact_form.custom_fields))
      else
        agent_fields = generate_field_hash(current_account.contact_form.default_contact_fields)
        agent_fields.reject! { |field| field[:name].eql?('change_department_head') }
        agent_fields.concat(construct_custom_field_mapping(current_user.viewable_custom_contact_fields))
        merge_field_options(agent_fields)
        field_groups = current_user.permissible_field_groups
        { agent_fields: agent_fields, user_field_groups: field_groups }
      end
    end

    def generate_field_hash(fld_hash)
      common_attributes = ->(name, props) {
        {
          name: name,
          dom_type: props[:dom_type],
          label: props[:label],
          field_type: props[:field_type],
          type: props[:field_type],
          type_as_token: name,
          required_for_admin: Agent::AGENT_MANDATORY_FIELDS.include?(name),
          editable_by_admin: Agent::AGENT_FRESHID_FIELDS.exclude?(name),
          account_id: current_account.id,
          deleted: false,
          visible_in_agent_portal: true,
          editable_in_agent_portal: Agent::AGENT_NON_EDITABLE_FIELDS.exclude?(name),
          required_in_agent_portal: Agent::AGENT_PROFILE_MANDATORY_FIELDS.include?(name),
          editable: false,
          agent_default_field: true
        }
      }

      msp_enabled = Account.current.features_included?(:msp_plugin)
      if current_account.old_sandbox?
        fld_hash.map do |fld_name, field_prop|
          common_attributes.call(fld_name.to_s, field_prop)
        end
      else
        fld_hash = construct_default_field_mapping(fld_hash)
        fld_hash.map do |field|
          if msp_enabled && (field[:name] == 'department' || field[:name] == 'department_head')
            field_label = 'user.' + field[:name] + '_msp'
            field[:label] = I18n.t(field_label)
          end
          common_attributes.call(field[:name], field).merge(
            id: field[:id],
            position: field[:position],
            user_field_group_id: field[:user_field_group_id],
            type: field[:type]
          )
        end
      end
    end

    def construct_custom_field_mapping fields
      fields.map do |field| 
        fld = field.as_json({ methods: [:dom_type, :admin_choices, :action, :type, :type_as_token, :editable]})
        fld.values.first.merge!(agent_default_field: false) if !current_account.old_sandbox?
        fld.values.first.symbolize_keys
      end
    end

    def construct_default_field_mapping(fields)
      fields.map do |field|
        fld = field.as_json({ methods: [:dom_type, :admin_choices, :action, :type, :type_as_token, :editable]})
        fld.values.first.symbolize_keys
      end
    end

    def merge_field_options(fields)
      fields.map do |field|
             field[:field_options] = { required_for_admin: field[:required_for_admin],
                                       required_in_agent_portal: field[:required_in_agent_portal],
                                       visible_in_agent_portal: field[:visible_in_agent_portal],
                                       editable_in_agent_portal: field[:editable_in_agent_portal],
                                       editable_by_admin: field[:editable_by_admin], agent_field: true,
                                       freshid_field: field[:name].in?(ContactForm::freshid_fields_constant) ? true : false
                                     }.to_json
     end
   end

    def load_objects(items = scoper)
      # This method has been overridden to avoid pagination.
      if current_account.old_sandbox?
        @agent_fields = items
      else
        @agent_fields = items[:agent_fields]
        @field_groups = items[:user_field_groups]
      end
    end

    def validate_url_params
      allowed_include = ::AgentConstants::ALLOWED_INCLUDE_PARAMS
      @include_validation = ApiIncludeValidation.new(params, allowed_include)
      render_errors @include_validation.errors, @include_validation.error_options unless @include_validation.valid?
    end

    def sideload_associations
      @include_validation.include_array.each { |_association| increment_api_credit_by(1) }
    end

    def validate_filter_params
      super([:include])
    end
end
