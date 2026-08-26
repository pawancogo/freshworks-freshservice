# frozen_string_literal: true
FactoryBot.define do
  factory :group do
    # Avoid Faker::Name.name collisions; groups are unique on account+type+name and account+type+ws+api_name.
    name { "Group-#{SecureRandom.hex(8)}" }
    description { Faker::Lorem.paragraph(sentence_count: 10) }
  end

  factory :agent_group, class: AgentGroup do |d|
  end

  factory :itil_release, class: Itil::Release do
    status { 1 }
    deleted { 0 }
    priority { 1 }
    subject { Faker::Lorem.sentence(word_count: 3) }
    release_type { 1 }
  end

  factory :itil_note, class: Itil::Note do
    body { Faker::Lorem.paragraph(sentence_count: 3) }
  end

  factory :itil_task, class: 'Itil::ItTask' do
    notify_before { 0 }
  end

  factory :itil_problem_field, class: Itil::ProblemField do
    description { (Faker::Lorem.words(number: 3).join(" ")) }
  end

  factory :itil_problem_custom_form_fields, class: Itil::ProblemField do
    label { "#{field_type}_#{Faker::Lorem.characters(number: 20)}" }
    name { generate_itil_label + "_#{Account.current.id}" }
    description { Faker::Lorem.sentence(word_count: 3) }
    active { 1 }
    field_type { 'custom_text' }
    position { 3 }
    required { true }
    required_for_closure { false }
    field_options { '{}' }
    workspace_id { Workspace.current.display_id }
    after(:create) do |custom_field|
      create(:itil_custom_form_field_ws_mapping, field_id: custom_field.id)
    end
  end

  factory :problem_custom_text_field, parent: :itil_problem_custom_form_fields do
    field_type { 'custom_text' }
  end

  factory :problem_custom_paragraph_field, parent: :itil_problem_custom_form_fields do
    field_type { 'custom_paragraph' }
  end

  factory :problem_custom_checkbox_field, parent: :itil_problem_custom_form_fields do
    field_type { 'custom_checkbox' }
  end

  factory :problem_custom_number_field, parent: :itil_problem_custom_form_fields do
    field_type { 'custom_number' }
  end

  factory :problem_custom_date_field, parent: :itil_problem_custom_form_fields do
    field_type { 'custom_date' }
  end

  factory :problem_custom_decimal_field, parent: :itil_problem_custom_form_fields do
    field_type { 'custom_decimal' }
  end

  factory :problem_custom_dropdown_field, class: Itil::ProblemField do
    transient do
      choice_count { 15 }
    end
    name { generate_itil_label + "_#{Account.current.id}" }
    label { "dropdown_#{Faker::Lorem.characters(number: 20)}" }
    description { Faker::Lorem.sentence(word_count: 3) }
    active { 1 }
    field_type { 'custom_dropdown' }
    position { 3 }
    required { true }
    required_for_closure { false }
    field_options { '{}' }
    workspace_id { Workspace.current.display_id }
    after(:create) do |custom_field, evaluator|
      pos = 0
      evaluator.choice_count.to_i.times do
        pos += 1
        create(:itil_picklist_value, pickable_id: custom_field.id, pickable_type: 'Itil::CustomFormField', value: "Choice #{pos}", position: pos)
      end
      create(:itil_custom_form_field_ws_mapping, field_id: custom_field.id)
    end
  end

  factory :problem_nested_field, class: Itil::ProblemField do |_t|
    transient do
      level_1_choice_count { 5 }
      level_2_choice_count { 10 }
      level_3_choice_count { 25 }
    end
    name { generate_itil_label + "_#{Account.current.id}" }
    label { "nested_#{Faker::Lorem.characters(number: 20)}" }
    description { Faker::Lorem.sentence(word_count: 3) }
    active { 1 }
    field_type { 'nested_field' }
    position { 3 }
    required { true }
    required_for_closure { false }
    field_options { '{}' }
    workspace_id { Workspace.current.display_id }
    after(:create) do |custom_field, evaluator|
      l1_pos = 0
      level = 1
      evaluator.level_1_choice_count.to_i.times do
        l1_pos += 1
        l1 = create(:itil_picklist_value, pickable_id: custom_field.id, pickable_type: 'Itil::CustomFormField', value: "L1 Choice #{l1_pos}", position: l1_pos)
        l2_pos = 0
        evaluator.level_2_choice_count.to_i.times do
          l2_pos += 1
          l2 = create(:itil_picklist_value, pickable_id: l1.id, pickable_type: 'Itil::PicklistValue', value: "L2 Choice #{l2_pos}", position: l2_pos)
          l3_pos = 0
          evaluator.level_3_choice_count.to_i.times do
            l3_pos += 1
            create(:itil_picklist_value, pickable_id: l2.id, pickable_type: 'Itil::PicklistValue', value: "L3 Choice #{l3_pos}", position: l3_pos)
          end
        end
      end

      create(:itil_custom_form_field_ws_mapping, field_id: custom_field.id)

      2.times do
        # For level 2 and level 3 fields
        level += 1
        lbl = generate_itil_label
        create(:itil_nested_fields, custom_form_field_id: custom_field.id, name: "#{lbl}_#{Account.current.id}", label: lbl, level: level, workspace_id: Workspace.current.display_id)
      end
    end
  end

  factory :itil_change_custom_form_fields, class: Itil::ChangeField do
    label { "#{field_type}_#{Faker::Lorem.characters(number: 20)}" }
    name { generate_itil_label + "_#{Account.current.id}" }
    description { Faker::Lorem.sentence(word_count: 3) }
    active { 1 }
    field_type { 'custom_text' }
    position { 3 }
    required { true }
    required_for_closure { false }
    field_options { '{}' }
    workspace_id { Workspace.current.display_id }
    after(:create) do |custom_field|
      create(:itil_custom_form_field_ws_mapping, field_id: custom_field.id)
    end
  end

  factory :change_custom_text_field, parent: :itil_change_custom_form_fields do |_t|
    field_type { 'custom_text' }
  end

  factory :change_custom_paragraph_field, parent: :itil_change_custom_form_fields do |_t|
    field_type { 'custom_paragraph' }
  end

  factory :change_custom_checkbox_field, parent: :itil_change_custom_form_fields do |_t|
    field_type { 'custom_checkbox' }
  end

  factory :change_custom_number_field, parent: :itil_change_custom_form_fields do
    field_type { 'custom_number' }
  end

  factory :change_custom_date_field, parent: :itil_change_custom_form_fields do
    field_type { 'custom_date' }
    field_options { '{"date_only":true}' }
  end

  factory :change_custom_decimal_field, parent: :itil_change_custom_form_fields do |_t|
    field_type { 'custom_decimal' }
  end

  factory :change_custom_dropdown_field, class: Itil::ChangeField do |_t|
    transient do
      choice_count { 15 }
    end
    label { "dropdown_#{Faker::Lorem.characters(number: 20)}" }
    name { generate_itil_label + "_#{Account.current.id}" }
    description { Faker::Lorem.sentence(word_count: 3) }
    active { 1 }
    field_type { 'custom_dropdown' }
    position { 3 }
    required { true }
    field_options { '{}' }
    workspace_id { Workspace.current.display_id }
    after(:create) do |custom_field, evaluator|
      pos = 0
      evaluator.choice_count.to_i.times do
        pos += 1
        create(:itil_picklist_value, pickable_id: custom_field.id, pickable_type: 'Itil::CustomFormField', value: "Choice #{pos}", position: pos)
      end
      create(:itil_custom_form_field_ws_mapping, field_id: custom_field.id)
    end
  end

  factory :change_custom_multi_select_dropdown_field, parent: :change_custom_dropdown_field do |_t|
    field_type { 'custom_multi_select_dropdown' }
    label { "multi_select_#{Faker::Lorem.characters(number: 20)}" }
    name { "msf_#{label}_#{Account.current.id}" }
  end

  factory :change_nested_field, class: Itil::ChangeField do |_t|
    transient do
      level_1_choice_count { 5 }
      level_2_choice_count { 10 }
      level_3_choice_count { 25 }
    end
    label { "nested_#{Faker::Lorem.characters(number: 20)}" }
    name { generate_itil_label + "_#{Account.current.id}" }
    description { Faker::Lorem.sentence(word_count: 3) }
    active { 1 }
    field_type { 'nested_field' }
    position { 3 }
    required { true }
    required_for_closure { false }
    field_options { '{}' }
    workspace_id { Workspace.current.display_id }
    after(:create) do |custom_field, evaluator|
      l1_pos = 0
      level = 1
      evaluator.level_1_choice_count.to_i.times do
        l1_pos += 1
        l1 = create(:itil_picklist_value, pickable_id: custom_field.id, pickable_type: 'Itil::CustomFormField', value: "L1 Choice #{l1_pos}", position: l1_pos)
        l2_pos = 0
        evaluator.level_2_choice_count.to_i.times do
          l2_pos += 1
          l2 = create(:itil_picklist_value, pickable_id: l1.id, pickable_type: 'Itil::PicklistValue', value: "L2 Choice #{l2_pos}", position: l2_pos)
          l3_pos = 0
          evaluator.level_3_choice_count.to_i.times do
            l3_pos += 1
            create(:itil_picklist_value, pickable_id: l2.id, pickable_type: 'Itil::PicklistValue', value: "L3 Choice #{l3_pos}", position: l3_pos)
          end
        end
      end

      create(:itil_custom_form_field_ws_mapping, field_id: custom_field.id)

      2.times do
        # For level 2 and level 3 fields
        level += 1
        lbl = generate_itil_label
        create(:itil_nested_fields, custom_form_field_id: custom_field.id, name: "#{lbl}_#{Account.current.id}", label: lbl, level: level, workspace_id: Workspace.current.display_id)
      end
    end
  end

  factory :change_custom_content_field, parent: :itil_change_custom_form_fields do |_t|
    field_type { 'custom_content' }
    field_options { { content_details: Faker::Lorem.characters(number: 20) } }
  end

  factory :itil_release_custom_form_fields, class: Itil::ReleaseField do
    label { "#{field_type}_#{Faker::Lorem.characters(number: 20)}" }
    name { generate_itil_label + "_#{Account.current.id}" }
    description { Faker::Lorem.sentence(word_count: 3) }
    active { 1 }
    field_type { 'custom_text' }
    position { 3 }
    required { true }
    required_for_closure { false }
    field_options { '{}' }
    workspace_id { Workspace.current.display_id }
    after(:create) do |custom_field|
      create(:itil_custom_form_field_ws_mapping, field_id: custom_field.id)
    end
  end

  factory :release_custom_text_field, parent: :itil_release_custom_form_fields do |_t|
    field_type { 'custom_text' }
  end

  factory :release_custom_paragraph_field, parent: :itil_release_custom_form_fields do |_t|
    field_type { 'custom_paragraph' }
  end

  factory :release_custom_checkbox_field, parent: :itil_release_custom_form_fields do
    field_type { 'custom_checkbox' }
  end

  factory :release_custom_number_field, parent: :itil_release_custom_form_fields do
    field_type { 'custom_number' }
  end

  factory :release_custom_date_field, parent: :itil_release_custom_form_fields do
    field_type { 'custom_date' }
    field_options { '{"date_only":true}' }
  end

  factory :release_custom_decimal_field, parent: :itil_release_custom_form_fields do
    field_type { 'custom_decimal' }
  end

  factory :release_custom_dropdown_field, class: Itil::ReleaseField do |_t|
    transient do
      choice_count { 15 }
    end
    label { "#{field_type}_#{Faker::Lorem.characters(number: 20)}" }
    name { generate_itil_label + "_#{Account.current.id}" }
    description { Faker::Lorem.sentence(word_count: 3) }
    active { 1 }
    field_type { 'custom_dropdown' }
    position { 3 }
    required { true }
    required_for_closure { false }
    field_options { '{}' }
    workspace_id { Workspace.current.display_id }
    after(:create) do |custom_field, evaluator|
      pos = 0
      evaluator.choice_count.to_i.times do
        pos += 1
        create(:itil_picklist_value, pickable_id: custom_field.id, pickable_type: 'Itil::CustomFormField', value: "Choice #{pos}", position: pos)
      end
      create(:itil_custom_form_field_ws_mapping, field_id: custom_field.id)
    end
  end

  factory :release_nested_field, class: Itil::ReleaseField do |_t|
    transient do
      level_1_choice_count { 5 }
      level_2_choice_count { 10 }
      level_3_choice_count { 25 }
    end
    name { generate_itil_label + "_#{Account.current.id}" }
    label { "nested_#{Faker::Lorem.characters(number: 20)}" }
    description { Faker::Lorem.sentence(word_count: 3) }
    active { 1 }
    field_type { 'nested_field' }
    position { 3 }
    required { true }
    required_for_closure { false }
    field_options { '{}' }
    workspace_id { Workspace.current.display_id }
    after(:create) do |custom_field, evaluator|
      l1_pos = 0
      level = 1
      evaluator.level_1_choice_count.to_i.times do
        l1_pos += 1
        l1 = create(:itil_picklist_value, pickable_id: custom_field.id, pickable_type: 'Itil::CustomFormField', value: "L1 Choice #{l1_pos}", position: l1_pos)
        l2_pos = 0
        evaluator.level_2_choice_count.to_i.times do
          l2_pos += 1
          l2 = create(:itil_picklist_value, pickable_id: l1.id, pickable_type: 'Itil::PicklistValue', value: "L2 Choice #{l2_pos}", position: l2_pos)
          l3_pos = 0
          evaluator.level_3_choice_count.to_i.times do
            l3_pos += 1
            create(:itil_picklist_value, pickable_id: l2.id, pickable_type: 'Itil::PicklistValue', value: "L3 Choice #{l3_pos}", position: l3_pos)
          end
        end
      end

      create(:itil_custom_form_field_ws_mapping, field_id: custom_field.id)

      2.times do
        # For level 2 and level 3 fields
        level += 1
        lbl = generate_itil_label
        create(:itil_nested_fields, custom_form_field_id: custom_field.id, name: "#{lbl}_#{Account.current.id}", label: lbl, level: level, workspace_id: Workspace.current.display_id)
      end
    end
  end

  factory :itil_custom_form_field_ws_mapping, class: Itil::CustomFormFieldWsMapping do
    workspace_id { Workspace.current.display_id }
    position { 1000 }
  end

  factory :itil_nested_fields, class: Itil::NestedField do
  end

  factory :itil_change_field, class: Itil::ChangeField do
    description { (Faker::Lorem.words(number: 3).join(" ")) }
  end

  factory :itil_release_field, class: Itil::ReleaseField do
    description { (Faker::Lorem.words(number: 3).join(" ")) }
  end

  factory :itil_nested_field, class: Itil::NestedField do
    description { (Faker::Lorem.words(number: 3).join(" ")) }
  end

  factory :itil_change_analysis_field, class: Itil::ChangeAnalysisField do
    description { (Faker::Lorem.words(number: 3).join(" ")) }
  end

  factory :itil_picklist_value, class: Itil::PicklistValue do
  end

  factory :itil_requester_group, class: Itil::RequesterGroup do
    # Unique on account+workspace+name / api_name (DataPopulator creates many per run).
    name { "ItilRequesterGroup-#{SecureRandom.hex(8)}" }
    description { Faker::Lorem.paragraph(sentence_count: 20) }
  end

  factory :itil_requester_group_mapping, class: Itil::RequesterGroupMapping do
  end

  factory :itil_catalog_category, class: Catalog::Category do
    name { "#{Faker::Lorem.characters(number: 30)} #{Time.zone.now.strftime('%s')}" }
    description { Faker::Lorem.paragraph(sentence_count: 3) }
  end

  factory :itil_catalog_item, class: Catalog::Item do
    name { "#{Faker::Lorem.characters(number: 30)} #{Time.zone.now.strftime('%s')}" }
    description { Faker::Lorem.paragraph(sentence_count: 3) }
    short_description { Faker::Lorem.sentence(word_count: 3) }
    visibility { Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }
  end

  factory :itil_schedule, class: Itil::Schedule do
    name { "#{Faker::Lorem.characters(number: 30)}" }
    status { Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample }
    schedule_type { Itil::ScheduleConstants::SCHEDULE_TYPE_CLASS_NAMES_BY_KEY.keys.sample }
  end

  factory :announcement, class: Itil::Announcement do
    title { Faker::Lorem.characters(number: 30) }
    user { @agent || (FactoryBot.create :user, email: "#{Time.zone.now.strftime('%y%m%d%H%M%S')}#{Faker::Internet.email}") }
    planned_start_date { Time.zone.now }
  end

  factory :item_access_mapping, class: Itil::ItemAccessMapping do
  end

  factory :change_window, class: Itil::ChangeWindow do
  end
end

def generate_itil_label
  invalid_start_char = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '_', ' ']
  label = Faker::Lorem.characters(number: 20)
  label = 'cf_' + label if invalid_start_char.index(label[0])
  "#{label.strip.gsub(/\s/, '_').gsub(/\W/, '').downcase}".squeeze('_')
end

def generate_name
  "#{generate_itil_label}_#{Account.current.id}"
end
