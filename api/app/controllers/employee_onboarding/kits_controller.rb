# frozen_string_literal: true

class EmployeeOnboarding::KitsController < ApiApplicationController
  include OnboardingHelper
  include DefaultLocaleConcern

  around_replica_for(actions: %i[index show])

  before_action :valid_eob_setup?

  def index
    super
    render_item(item: @items, blue_print_view: :associated_skeleton, root_name: :onboarding_kits)
  end

  def show
    render_item
  end

  def create
    @item.save ? render_item : render_custom_errors
  end

  def update
    @item.update(update_attrib) ? render_item : render_custom_errors
  end

  private

  def accessible_permit_keys
    [:name, :actor_id, {items: [:id, :required, prefillData: [:name, :value, :field_type, :rule_type, {nested_rules: [:name, :value]}, :nested_label]]}, {conditions: {}}]
  end

  def scoper
    current_account.onboarding_kits
  end

  def validate_params # handled this for rendering Empty field Validation errors
    onboarding_kit = EmployeeOnboarding::KitValidation.new(parse_params)
    render_custom_errors(onboarding_kit, true) unless onboarding_kit.valid?
  end

  def parse_params
    @parsed_params ||= {'action': params[:action]}.with_indifferent_access.tap do |kit_params|
          FormService::EmpOnboardingConstants::KIT_INPUT_FIELDS.each do |elem|
            kit_params[elem] = case elem
                         when :conditions then {"data": condition_data}
                             else params[cname][elem]
                               end
          end
        end
  end

  def condition_data
    return nil unless (data = params[cname].dig('conditions', 'data'))
    data.each { |f| f['value'].each_with_index { |value, index| f['value'][index] = sanitize_input(value) } }
  end

  def build_object
    @item = scoper.build
    @item.actor_id = actor_id
    @item.field_data = field_data_hash
    @item.item_data = items
  end

  def update_attrib
    {actor_id:  actor_id, field_data: field_data_hash, item_data: items}
  end

  def field_data_hash
    { name: name, conditions: conditions }
  end

  def render_item(item: @item, blue_print_view: :private_api_show, root_name: :onboarding_kit)
    @response_data = EmployeeOnboarding::KitBlueprint.render_as_hash(item, view: blue_print_view, root: root_name)
    render '/response'
  end

  FormService::EmpOnboardingConstants::KIT_INPUT_FIELDS.each do |elem|
    define_method "#{elem}" do
      parse_params[elem]
    end
  end

  def sanitize_input(value)
    value.is_a?(String) ? RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(value).try(:gsub, '&amp;', '&')) : value
  end
end
