# frozen_string_literal: true
FactoryBot.define do

  factory :ticket, class: Helpdesk::Ticket do
    to_email { Faker::Internet.email }
    ticket_type { "Incident" }
    subject { Faker::Lorem.sentence(word_count: 3) }
    cc_email { { cc_emails: [], fwd_emails: [], reply_cc: [] }.with_indifferent_access }
    ticket_body_attributes { FactoryBot.attributes_for(:ticket_body) }
  end

  factory :ticket_with_all_req_custom_fields, parent: :ticket do
  end

  factory :ticket_with_all_custom_fields, parent: :ticket do
  end

  factory :ticket_body, class: Helpdesk::TicketBody do
    description { Faker::Lorem.paragraph(sentence_count: rand(1..10)) }
    description_html { Faker::Lorem.paragraph(sentence_count: rand(1..10)) }
  end

  factory :helpdesk_note, class: Helpdesk::Note do |_n|
    notable_type { 'Helpdesk::Ticket' }
    private { false }
    incoming { true }
    user_id { Account.current.agents.last.user_id }
    notable_id { ticket.id }
    note_body_attributes { FactoryBot.attributes_for(:note_body) }
  end

  factory :note_body, class: Helpdesk::NoteBody do
    body { Faker::Lorem.paragraph(sentence_count: rand(1..10)) }
    body_html { Faker::Lorem.paragraph(sentence_count: rand(1..10)) }
  end

  factory :tag, class: Helpdesk::Tag do
    name { Faker::Lorem.characters(number: 15) }
    factory :ticket_tags do
      after(:create) do |tag|
        taggable = Account.current.tickets.sample
        create(:tag_uses, { tag_id: tag.id, taggable_type: 'Helpdesk::Ticket', taggable_id: taggable.id, workspace_id: Workspace.current.display_id })
        taggable.send_to_esv2(true)
      end
    end

    factory :user_tags do
      after(:create) do |tag|
        taggable = Account.current.users.sample
        create(:tag_uses, { tag_id: tag.id, taggable_type: 'User', taggable_id: taggable.id, workspace_id: Workspace.current.display_id })
        taggable.send_to_esv2(true)
      end
    end

    factory :contact_tags do
      after(:create) do |tag|
        taggable = Account.current.contacts.sample
        create(:tag_uses, { tag_id: tag.id, taggable_type: 'User', taggable_id: taggable.id, workspace_id: Workspace.current.display_id })
        taggable.send_to_esv2(true)
      end
    end

    factory :article_tags do
      after(:create) do |tag|
        taggable = Account.current.solution_articles.sample
        create(:tag_uses, { tag_id: tag.id, taggable_type: 'Solution::Article', taggable_id: taggable.id, workspace_id: Workspace.current.display_id })
        taggable.send_to_esv2(true)
      end
    end

    factory :all_tags do
      after(:create) do |tag|
        ticket_taggable = Account.current.tickets.sample
        agent_taggable = Account.current.users.technicians.sample
        contact_taggable = Account.current.contacts.sample
        article_taggable = Account.current.solution_articles.sample
        create(:tag_uses, { tag_id: tag.id, taggable_type: 'Helpdesk::Ticket', taggable_id: ticket_taggable.id, workspace_id: Workspace.current.display_id })
        create(:tag_uses, { tag_id: tag.id, taggable_type: 'User', taggable_id: agent_taggable.id, workspace_id: Workspace.current.display_id })
        create(:tag_uses, { tag_id: tag.id, taggable_type: 'User', taggable_id: contact_taggable.id, workspace_id: Workspace.current.display_id })
        create(:tag_uses, { tag_id: tag.id, taggable_type: 'Solution::Article', taggable_id: article_taggable.id, workspace_id: Workspace.current.display_id })
        ticket_taggable.send_to_esv2(true)
        agent_taggable.send_to_esv2(true)
        contact_taggable.send_to_esv2(true)
        article_taggable.send_to_esv2(true)
      end
    end
  end

  factory :tag_uses, class: Helpdesk::TagUse do |d|
  end

  factory :subscription, class: Helpdesk::Subscription do |s|
  end

  factory :time_sheet, class: 'Helpdesk::TimeSheet' do
    start_time { Time.zone.now }
    time_spent { 0 }
    timer_running { false }
    billable { false }
    note { Faker::Lorem.sentence(word_count: 3) }
    executed_at { Time.zone.now }
    workable_type { "Helpdesk::Ticket" }
  end

  factory :reminder, class: Helpdesk::Reminder do |_r|
    body { Faker::Lorem.sentence(word_count: 3) }
    deleted { false }
  end

  factory :flexifield_def_entry, class: FlexifieldDefEntry do |_f|
    flexifield_order { 3 }
    flexifield_coltype { "paragraph" }
  end

  factory :ticket_field, class: Helpdesk::TicketField do |_t|
    description { Faker::Lorem.sentence(word_count: 3) }
    field_type { "custom_paragraph" }
    position { 3 }
    required { false }
    visible_in_portal { true }
    editable_in_portal { true }
    required_in_portal { false }
    required_for_closure { false }
  end

  factory :custom_text_field, parent: :ticket_field do
    field_type { 'custom_text' }
    label { "#{field_type}_#{generate_helpdesk_label}" }
    label_in_portal { label }
    name { "#{label}_#{Account.current.id}" }
    workspace_id { Workspace.current.display_id }
    required { true }
    after(:create) do |ticket_field|
      create(:ticket_field_ws_mapping, field_id: ticket_field.id)
    end
  end

  factory :custom_paragraph_field, parent: :custom_text_field do
    field_type { 'custom_paragraph' }
  end

  factory :custom_multi_select_dropdown_field, class: Helpdesk::TicketField do
    transient do
      choice_count { 15 }
    end
    description { Faker::Lorem.sentence(word_count: 3) }
    field_type { 'custom_multi_select_dropdown' }
    label { generate_helpdesk_label }
    label_in_portal { label }
    name { "msf_#{label}_#{Account.current.id}" }
    position { 3 }
    required { true }
    visible_in_portal { true }
    editable_in_portal { true }
    required_in_portal { false }
    required_for_closure { false }
    workspace_id { Workspace.current.display_id }
    after(:create) do |ticket_field, evaluator|
      create(:ticket_field_ws_mapping, field_id: ticket_field.id)
      pos = 0
      evaluator.choice_count.to_i.times do
        pos += 1
        # Unique on (account_id, pickable_type, pickable_id, value) and api_name path.
        create(:picklist_value, pickable_id: ticket_field.id, pickable_type: 'Helpdesk::TicketField', value: "choice-#{pos}-#{SecureRandom.hex(6)}", position: pos)
      end
    end
  end

  factory :custom_flexifield_def_entry, class: FlexifieldDefEntry do
    flexifield_def_id { Account.current.ticket_field_def.id }
    flexifield_name { ff_available_name(flexifield_coltype) }
    flexifield_alias { "#{generate_helpdesk_label}_#{flexifield_coltype}_#{Account.current.id}" }
    flexifield_order { 5 }
    workspace_id { Workspace.current.display_id }

    after(:create) do |ff_def_entry_field|
      field = FactoryBot.create(:ticket_field,
                                flexifield_def_entry: ff_def_entry_field,
                                field_type: "custom_#{ff_def_entry_field.flexifield_coltype}",
                                name: ff_def_entry_field.flexifield_alias,
                                label: "#{ff_def_entry_field.flexifield_coltype}_#{Faker::Lorem.characters(number: 20)}",
                                label_in_portal: "#{ff_def_entry_field.flexifield_coltype}_#{Faker::Lorem.characters(number: 20)}",
                                workspace_id: Workspace.current.display_id,
                                required: true)
      create(:ticket_field_ws_mapping, field_id: field.id)
    end
  end

  factory :custom_checkbox_field, parent: :custom_flexifield_def_entry do
    flexifield_coltype { 'checkbox' }
  end

  factory :custom_number_field, parent: :custom_flexifield_def_entry do
    flexifield_coltype { 'number' }
  end

  factory :custom_date_field, parent: :custom_flexifield_def_entry do
    flexifield_coltype { 'date' }
  end

  factory :custom_decimal_field, parent: :custom_flexifield_def_entry do
    flexifield_coltype { 'decimal' }
  end

  factory :custom_dropdown_field, class: FlexifieldDefEntry do
    type = 'dropdown'
    transient do
      choice_count { 15 }
    end
    flexifield_def_id { Account.current.ticket_field_def.id }
    flexifield_name { ff_available_name(type) }
    flexifield_alias { "#{generate_helpdesk_label}_#{type}_#{Account.current.id}" }
    flexifield_coltype { type }
    flexifield_order { 5 }
    workspace_id { Workspace.current.display_id }

    after(:create) do |ff_def_entry_field, evaluator|
      lbl = "#{generate_helpdesk_label}_#{type}"
      field = FactoryBot.create(:ticket_field,
                                flexifield_def_entry: ff_def_entry_field,
                                field_type: "custom_#{type}",
                                name: ff_def_entry_field.flexifield_alias,
                                label: lbl,
                                label_in_portal: lbl,
                                workspace_id: Workspace.current.display_id,
                                required: true)
      create(:ticket_field_ws_mapping, field_id: field.id)
      pos = 0
      evaluator.choice_count.to_i.times do
        pos += 1
        create(:picklist_value, pickable_id: field.id, pickable_type: 'Helpdesk::TicketField', value: "Choice #{pos}", position: pos)
      end
    end
  end

  factory :nested_field, class: FlexifieldDefEntry do
    type = 'dropdown'
    ori_type = 'nested_field'
    transient do
      level_1_choice_count { 5 }
      level_2_choice_count { 10 }
      level_3_choice_count { 25 }
    end
    flexifield_def_id { Account.current.ticket_field_def.id }
    flexifield_name { ff_available_name(type) }
    flexifield_alias { "#{generate_helpdesk_label}_#{Account.current.id}" }
    flexifield_coltype { type }
    flexifield_order { 5 }
    workspace_id { Workspace.current.display_id }

    after(:create) do |ff_def_entry_field, evaluator|
      lbl = "#{generate_helpdesk_label}_#{ori_type}"
      field = FactoryBot.create(:ticket_field,
                                flexifield_def_entry: ff_def_entry_field,
                                field_type: ori_type,
                                name: ff_def_entry_field.flexifield_alias,
                                label: lbl,
                                label_in_portal: lbl,
                                workspace_id: Workspace.current.display_id,
                                required: true)
      create(:ticket_field_ws_mapping, field_id: field.id)
      l1_pos = 0
      level = 1
      evaluator.level_1_choice_count.to_i.times do
        l1_pos += 1
        l1 = create(:picklist_value, pickable_id: field.id, pickable_type: 'Helpdesk::TicketField', value: "L1 Choice #{l1_pos}", position: l1_pos)
        l2_pos = 0
        evaluator.level_2_choice_count.to_i.times do
          l2_pos += 1
          l2 = create(:picklist_value, pickable_id: l1.id, pickable_type: 'Helpdesk::PicklistValue', value: "L2 Choice #{l2_pos}", position: l2_pos)
          l3_pos = 0
          evaluator.level_3_choice_count.to_i.times do
            l3_pos += 1
            create(:picklist_value, pickable_id: l2.id, pickable_type: 'Helpdesk::PicklistValue', value: "L3 Choice #{l3_pos}", position: l3_pos)
          end
        end
      end

      2.times do
        # For level 2 and level 3 fields
        level += 1
        flexi_field_label = generate_helpdesk_label
        ent_hash = {
          flexifield_def_id: Account.current.ticket_field_def.id,
          flexifield_name: ff_available_name(type),
          flexifield_alias: "#{flexi_field_label}_#{Account.current.id}",
          flexifield_coltype: type,
          flexifield_order: 5,
          workspace_id: Workspace.current.display_id
        }

        ent = create(:flexifield_def_entry, ent_hash)
        hsh = { flexifield_def_entry_id: ent.id, ticket_field_id: field.id, name: ent.flexifield_alias, label: flexi_field_label, label_in_portal: flexi_field_label, level: level, workspace_id: Workspace.current.display_id }
        create(:nested_ticket_field, hsh)
      end
    end
  end

  factory :custom_content_field, class: Helpdesk::TicketField do
    description { Faker::Lorem.sentence(word_count: 3) }
    field_type { 'custom_content' }
    label { generate_helpdesk_label }
    label_in_portal { generate_helpdesk_label }
    name { generate_name }
    position { 3 }
    editable_in_portal { true }
    field_options { { content_details: Faker::Lorem.characters(number: 20) } }
    workspace_id { Workspace.current.display_id }
    after(:create) do |ticket_field|
      create(:ticket_field_ws_mapping, field_id: ticket_field.id)
    end
  end

  factory :ticket_field_ws_mapping, class: Helpdesk::TicketFieldWsMapping do
    workspace_id { Workspace.current.display_id }
    position { 1000 }
  end

  factory :nested_ticket_field, class: Helpdesk::NestedTicketField do |f|
  end

  factory :picklist_value, class: Helpdesk::PicklistValue do |f|
  end

  factory :section, class: Helpdesk::Section do |_s|
    field_type { 1 }
  end

  factory :section_picklist_mapping, class: Helpdesk::SectionPicklistValueMapping do |_s|
  end

  factory :section_field, class: Helpdesk::SectionField do |_s|
    base_field_type { 'Helpdesk::TicketField' }
  end

  factory :sla_policies, class: Helpdesk::SlaPolicy do |_f|
    name { "Test Sla Policy" }
    conditions { HashWithIndifferentAccess.new({ source: ["3"], company_id: "" }) }
  end

  factory :ticket_sla_policies, class: Helpdesk::SlaPolicy do
    name { Faker::Lorem.characters(number: 15) }
    description { Faker::Lorem.sentences(number: 3).join }
    conditions { HashWithIndifferentAccess.new({ source: ["#{Account.current.ticket_sources.map(&:choice_id).sample}"], group_id: ["#{Account.current.groups.ids.sample}"] }) }
    workspace_id { Workspace.current.display_id }
    after(:create) do |sla_policy|
      time_in_seconds = Helpdesk::SlaDetail::TIME_UNITS[2]
      resolution_time = [time_in_seconds * 4, time_in_seconds * 4, time_in_seconds * 3, time_in_seconds * 2] # [low, medium, high, urgent]
      response_time = [time_in_seconds * 3, time_in_seconds * 3, time_in_seconds * 2, time_in_seconds]
      TicketConstants::PRIORITY_NAMES_BY_KEY.keys.each do |priority|
        create(:sla_details,
               {
                 priority: priority,
                 response_time: response_time[priority - 1],
                 resolution_time: resolution_time[priority - 1],
                 sla_policy: sla_policy
               }
        )
      end
    end
  end

  factory :sla_details, class: Helpdesk::SlaDetail do |f|
    name { "SlaDetail-#{SecureRandom.hex(6)}" }
    priority { f.priority }
    response_time { f.response_time }
    resolution_time { f.resolution_time }
    response_time_unit { 2 }
    resolution_time_unit { 2 }
  end

  factory :ola_policies, class: Helpdesk::OlaPolicy do |f|
  end

  factory :ola_details, class: Helpdesk::OlaDetail do |f|
  end

  factory :data_export, class: DataExport do |_d|
    status { 4 }
    token { Digest::SHA1.hexdigest "#{Time.now.to_f}" }
  end

  factory :achieved_quest, class: AchievedQuest do |_d|
    quest_id { 1 }
  end

  factory :support_score, class: SupportScore do |d|
  end

  factory :cloud_file, class: Helpdesk::CloudFile do |d|
  end

  factory :contact_field_data, class: ContactFieldData do |d|
  end

  factory :flexifield, class: 'Flexifield' do |d|
  end

  factory :ticket_templates, class: Itil::FormTemplate do |_t|
    sequence(:name) { |n| "Testing Ticket Template#{n}" }
    description { Faker::Lorem.sentence(word_count: 10) }
    template_type { 1 }
  end

  factory :ticket_source, class: Helpdesk::TicketSource do
    sequence(:name) { |n| "Testing Ticket Template#{n}" }
    choice_id { 23 }
    value { 'MS_teams' }
    position { 2 }
    field_type { 1 }
    created_at { Time.zone.now }
    updated_at { Time.zone.now }
  end

  factory :change_templates, class: Itil::FormTemplate do |_t|
    sequence(:name) { |n| "Testing Change Template#{n}" }
    description { Faker::Lorem.sentence(word_count: 10) }
    template_type { 2 }
  end

  factory :config, class: Config do |t|
  end

  factory :post, class: Post do |_t|
    body_html { Faker::Lorem.sentence(word_count: 10) }
  end

  factory :form_template, class: Itil::FormTemplate do
    name { Faker::Lorem.sentence(word_count: 3) }
    description { Faker::Lorem.sentence(word_count: 10) }
    template_type { 1 }
  end

  factory :ticket_statuses, class: Helpdesk::TicketStatus do |t|
  end

  factory :ticket_responders, class: Helpdesk::TicketResponder do |t|
  end
end

def generate_helpdesk_label(unwanted_prefixes = %w[msf lf cf])
  safe_first_chars = ('a'..'z').to_a - unwanted_prefixes.map { |p| p[0] }
  safe_first_chars.sample + Faker::Lorem.characters(number: 19)
end

def generate_name
  "#{generate_helpdesk_label}_#{Account.current.id}"
end

def ff_available_name(type)
  (Ticket::TicketField::ControllerMethods::FIELD_COLUMN_MAPPING[type][1] -
    Account.current.ticket_field_def.flexifield_def_entries.where(flexifield_coltype: Ticket::TicketField::ControllerMethods::FIELD_COLUMN_MAPPING[type][0]).collect { |ff_entry| ff_entry.flexifield_name }).first
end
